-- OtakuVerse v1 / Social schema

create table if not exists public.likes (
  user_id uuid not null references public.profiles(id) on delete cascade,
  character_id uuid not null references public.characters(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(user_id, character_id)
);
create table if not exists public.favorites (
  user_id uuid not null references public.profiles(id) on delete cascade,
  character_id uuid not null references public.characters(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(user_id, character_id)
);
create table if not exists public.follows (
  follower_id uuid not null references public.profiles(id) on delete cascade,
  following_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(follower_id, following_id),
  check (follower_id <> following_id)
);
create table if not exists public.comments (
  id uuid primary key default gen_random_uuid(),
  character_id uuid not null references public.characters(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  parent_id uuid references public.comments(id) on delete set null,
  body text not null check (char_length(body) between 1 and 3000),
  status text not null default 'visible' check (status in ('visible','hidden','deleted')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists public.comment_likes (
  user_id uuid not null references public.profiles(id) on delete cascade,
  comment_id uuid not null references public.comments(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(user_id, comment_id)
);
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  actor_id uuid references public.profiles(id) on delete set null,
  type text not null check (type in ('like','comment','comment_reply','follow','moderation')),
  character_id uuid references public.characters(id) on delete cascade,
  comment_id uuid references public.comments(id) on delete cascade,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists likes_character_idx on public.likes(character_id, created_at desc);
create index if not exists favorites_user_idx on public.favorites(user_id, created_at desc);
create index if not exists follows_following_idx on public.follows(following_id, created_at desc);
create index if not exists comments_character_idx on public.comments(character_id, created_at desc) where status='visible';
create index if not exists comments_parent_idx on public.comments(parent_id);
create index if not exists notifications_recipient_idx on public.notifications(recipient_id, created_at desc);

-- Maintain counters in the database; clients must never submit counts.
create or replace function public.adjust_character_counter()
returns trigger language plpgsql security definer set search_path = '' as $$
declare delta integer;
begin
  delta := case when tg_op='INSERT' then 1 else -1 end;
  if tg_table_name='likes' then
    update public.characters set like_count=greatest(0,like_count+delta) where id=coalesce(new.character_id,old.character_id);
  elsif tg_table_name='favorites' then
    update public.characters set favorite_count=greatest(0,favorite_count+delta) where id=coalesce(new.character_id,old.character_id);
  elsif tg_table_name='comments' then
    if tg_op='INSERT' then
      if new.status='visible' then update public.characters set comment_count=comment_count+1 where id=new.character_id; end if;
    else
      if old.status='visible' and (tg_op='DELETE' or new.status <> 'visible') then update public.characters set comment_count=greatest(0,comment_count-1) where id=old.character_id; end if;
      if tg_op='UPDATE' and old.status <> 'visible' and new.status='visible' then update public.characters set comment_count=comment_count+1 where id=new.character_id; end if;
    end if;
  end if;
  return coalesce(new,old);
end;
$$;
drop trigger if exists likes_counter on public.likes;
create trigger likes_counter after insert or delete on public.likes for each row execute function public.adjust_character_counter();
drop trigger if exists favorites_counter on public.favorites;
create trigger favorites_counter after insert or delete on public.favorites for each row execute function public.adjust_character_counter();
drop trigger if exists comments_counter on public.comments;
create trigger comments_counter after insert or delete or update of status on public.comments for each row execute function public.adjust_character_counter();
drop trigger if exists comments_updated_at on public.comments;
create trigger comments_updated_at before update on public.comments for each row execute function public.set_updated_at();

-- Validate reply target belongs to the same character. Replies can be nested in storage;
-- the UI may choose to render only two levels initially.
create or replace function public.check_comment_parent()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.parent_id is not null and not exists (
    select 1 from public.comments p where p.id=new.parent_id and p.character_id=new.character_id
  ) then raise exception 'Parent comment must belong to the same character'; end if;
  return new;
end;
$$;
drop trigger if exists comments_parent_check on public.comments;
create trigger comments_parent_check before insert or update of parent_id, character_id on public.comments
for each row execute function public.check_comment_parent();

-- Notification creation is server-side, not accepted from arbitrary browser payloads.
create or replace function public.notify_like()
returns trigger language plpgsql security definer set search_path = '' as $$
declare owner uuid;
begin
  select owner_id into owner from public.characters where id=new.character_id;
  if owner is not null and owner <> new.user_id then
    insert into public.notifications(recipient_id,actor_id,type,character_id)
    values(owner,new.user_id,'like',new.character_id);
  end if;
  return new;
end;
$$;
drop trigger if exists likes_notify on public.likes;
create trigger likes_notify after insert on public.likes for each row execute function public.notify_like();

create or replace function public.notify_follow()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.notifications(recipient_id,actor_id,type)
  values(new.following_id,new.follower_id,'follow');
  return new;
end;
$$;
drop trigger if exists follows_notify on public.follows;
create trigger follows_notify after insert on public.follows for each row execute function public.notify_follow();

create or replace function public.notify_comment()
returns trigger language plpgsql security definer set search_path = '' as $$
declare owner uuid; parent_author uuid;
begin
  select owner_id into owner from public.characters where id=new.character_id;
  if new.parent_id is not null then
    select author_id into parent_author from public.comments where id=new.parent_id;
    if parent_author is not null and parent_author <> new.author_id then
      insert into public.notifications(recipient_id,actor_id,type,character_id,comment_id)
      values(parent_author,new.author_id,'comment_reply',new.character_id,new.id);
    end if;
  elsif owner is not null and owner <> new.author_id then
    insert into public.notifications(recipient_id,actor_id,type,character_id,comment_id)
    values(owner,new.author_id,'comment',new.character_id,new.id);
  end if;
  return new;
end;
$$;
drop trigger if exists comments_notify on public.comments;
create trigger comments_notify after insert on public.comments for each row when (new.status='visible') execute function public.notify_comment();
