-- OtakuVerse v1 / Core schema
-- Run in Supabase SQL Editor using a trusted project owner account.

create extension if not exists pgcrypto;

create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end;
$$;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text not null unique check (char_length(username) between 3 and 30),
  display_name text not null default 'New creator' check (char_length(display_name) <= 60),
  avatar_path text,
  bio text not null default '' check (char_length(bio) <= 500),
  website_url text,
  locale text not null default 'en',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.worlds (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 100),
  description text not null default '' check (char_length(description) <= 10000),
  visibility text not null default 'public' check (visibility in ('public','private')),
  cover_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.characters (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  world_id uuid references public.worlds(id) on delete set null,
  name text not null check (char_length(name) between 1 and 100),
  tagline text not null default '' check (char_length(tagline) <= 180),
  description text not null default '' check (char_length(description) <= 20000),
  personality text not null default '',
  age_text text not null default '',
  species text not null default '',
  tags text[] not null default '{}',
  visibility text not null default 'public' check (visibility in ('public','private')),
  status text not null default 'published' check (status in ('draft','published','hidden')),
  cover_path text,
  like_count bigint not null default 0 check (like_count >= 0),
  favorite_count bigint not null default 0 check (favorite_count >= 0),
  comment_count bigint not null default 0 check (comment_count >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.character_images (
  id uuid primary key default gen_random_uuid(),
  character_id uuid not null references public.characters(id) on delete cascade,
  owner_id uuid not null references public.profiles(id) on delete cascade,
  storage_bucket text not null check (storage_bucket in ('public-characters','private-characters')),
  storage_path text not null,
  alt_text text not null default '' check (char_length(alt_text) <= 300),
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  unique(storage_bucket, storage_path)
);

create table if not exists public.character_relations (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  source_character_id uuid not null references public.characters(id) on delete cascade,
  target_character_id uuid not null references public.characters(id) on delete cascade,
  relation_label text not null check (char_length(relation_label) between 1 and 80),
  description text not null default '' check (char_length(description) <= 1000),
  created_at timestamptz not null default now(),
  check (source_character_id <> target_character_id),
  unique(source_character_id, target_character_id, relation_label)
);

create index if not exists characters_public_feed_idx on public.characters (created_at desc) where visibility='public' and status='published';
create index if not exists characters_owner_idx on public.characters(owner_id, updated_at desc);
create index if not exists characters_world_idx on public.characters(world_id);
create index if not exists worlds_owner_idx on public.worlds(owner_id);
create index if not exists character_images_character_idx on public.character_images(character_id, sort_order);
create index if not exists character_relations_source_idx on public.character_relations(source_character_id);

 drop trigger if exists profiles_updated_at on public.profiles;
create trigger profiles_updated_at before update on public.profiles for each row execute function public.set_updated_at();
drop trigger if exists worlds_updated_at on public.worlds;
create trigger worlds_updated_at before update on public.worlds for each row execute function public.set_updated_at();
drop trigger if exists characters_updated_at on public.characters;
create trigger characters_updated_at before update on public.characters for each row execute function public.set_updated_at();

-- Create a profile after Supabase Auth creates an account.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  candidate text;
begin
  candidate := coalesce(nullif(new.raw_user_meta_data->>'username',''), 'creator_' || substr(new.id::text,1,8));
  insert into public.profiles(id, username, display_name)
  values (new.id, candidate, coalesce(nullif(new.raw_user_meta_data->>'display_name',''), 'New creator'))
  on conflict (id) do nothing;
  return new;
end;
$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.handle_new_user();

-- Ensure a world linked to a character belongs to the same owner.
create or replace function public.check_character_world_owner()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.world_id is not null and not exists (
    select 1 from public.worlds w where w.id = new.world_id and w.owner_id = new.owner_id
  ) then raise exception 'World must belong to the character owner'; end if;
  return new;
end;
$$;
drop trigger if exists characters_world_owner_check on public.characters;
create trigger characters_world_owner_check before insert or update of world_id, owner_id on public.characters
for each row execute function public.check_character_world_owner();

-- Keep denormalized image owner in sync with character owner.
create or replace function public.check_character_image_owner()
returns trigger language plpgsql set search_path = '' as $$
begin
  if not exists (select 1 from public.characters c where c.id=new.character_id and c.owner_id=new.owner_id) then
    raise exception 'Image owner must match character owner';
  end if;
  return new;
end;
$$;
drop trigger if exists character_images_owner_check on public.character_images;
create trigger character_images_owner_check before insert or update on public.character_images
for each row execute function public.check_character_image_owner();
