-- OtakuVerse v1 / RLS policies
-- Admin status must be assigned only by trusted server-side tooling in auth.users app_metadata.
-- Never expose service_role/secret keys in browser code.

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce((auth.jwt()->'app_metadata'->>'role') = 'admin', false);
$$;

alter table public.profiles enable row level security;
alter table public.worlds enable row level security;
alter table public.characters enable row level security;
alter table public.character_images enable row level security;
alter table public.character_relations enable row level security;
alter table public.likes enable row level security;
alter table public.favorites enable row level security;
alter table public.follows enable row level security;
alter table public.comments enable row level security;
alter table public.comment_likes enable row level security;
alter table public.notifications enable row level security;

-- Profiles: public profile fields are readable; only owner/admin can modify.
drop policy if exists profiles_select_public on public.profiles;
create policy profiles_select_public on public.profiles for select to anon, authenticated using (true);
drop policy if exists profiles_insert_self on public.profiles;
create policy profiles_insert_self on public.profiles for insert to authenticated with check (id=auth.uid());
drop policy if exists profiles_update_self on public.profiles;
create policy profiles_update_self on public.profiles for update to authenticated using (id=auth.uid() or public.is_admin()) with check (id=auth.uid() or public.is_admin());

-- Worlds: public worlds are visible to everyone; private worlds only to owner/admin.
drop policy if exists worlds_select_visible on public.worlds;
create policy worlds_select_visible on public.worlds for select to anon, authenticated using (visibility='public' or owner_id=auth.uid() or public.is_admin());
drop policy if exists worlds_insert_owner on public.worlds;
create policy worlds_insert_owner on public.worlds for insert to authenticated with check (owner_id=auth.uid());
drop policy if exists worlds_update_owner on public.worlds;
create policy worlds_update_owner on public.worlds for update to authenticated using (owner_id=auth.uid() or public.is_admin()) with check (owner_id=auth.uid() or public.is_admin());
drop policy if exists worlds_delete_owner on public.worlds;
create policy worlds_delete_owner on public.worlds for delete to authenticated using (owner_id=auth.uid() or public.is_admin());

-- Characters: published public characters are browseable without login.
drop policy if exists characters_select_visible on public.characters;
create policy characters_select_visible on public.characters for select to anon, authenticated using (
  (visibility='public' and status='published' and (world_id is null or exists(select 1 from public.worlds w where w.id=world_id and w.visibility='public')))
  or owner_id=auth.uid() or public.is_admin()
);
drop policy if exists characters_insert_owner on public.characters;
create policy characters_insert_owner on public.characters for insert to authenticated with check (owner_id=auth.uid());
drop policy if exists characters_update_owner on public.characters;
create policy characters_update_owner on public.characters for update to authenticated using (owner_id=auth.uid() or public.is_admin()) with check (owner_id=auth.uid() or public.is_admin());
drop policy if exists characters_delete_owner on public.characters;
create policy characters_delete_owner on public.characters for delete to authenticated using (owner_id=auth.uid() or public.is_admin());

-- Character images and relations inherit access from the parent character.
drop policy if exists character_images_select_visible on public.character_images;
create policy character_images_select_visible on public.character_images for select to anon, authenticated using (
  exists(select 1 from public.characters c where c.id=character_id and ((c.visibility='public' and c.status='published') or c.owner_id=auth.uid() or public.is_admin()))
);
drop policy if exists character_images_insert_owner on public.character_images;
create policy character_images_insert_owner on public.character_images for insert to authenticated with check (
  owner_id=auth.uid() and exists(select 1 from public.characters c where c.id=character_id and c.owner_id=auth.uid())
);
drop policy if exists character_images_update_owner on public.character_images;
create policy character_images_update_owner on public.character_images for update to authenticated using (owner_id=auth.uid() or public.is_admin()) with check (owner_id=auth.uid() or public.is_admin());
drop policy if exists character_images_delete_owner on public.character_images;
create policy character_images_delete_owner on public.character_images for delete to authenticated using (owner_id=auth.uid() or public.is_admin());

drop policy if exists character_relations_select_visible on public.character_relations;
create policy character_relations_select_visible on public.character_relations for select to anon, authenticated using (
  exists(select 1 from public.characters c where c.id=source_character_id and ((c.visibility='public' and c.status='published') or c.owner_id=auth.uid() or public.is_admin()))
);
drop policy if exists character_relations_insert_owner on public.character_relations;
create policy character_relations_insert_owner on public.character_relations for insert to authenticated with check (
  owner_id=auth.uid() and exists(select 1 from public.characters c where c.id=source_character_id and c.owner_id=auth.uid())
  and exists(select 1 from public.characters c where c.id=target_character_id and (c.visibility='public' or c.owner_id=auth.uid()))
);
drop policy if exists character_relations_update_owner on public.character_relations;
create policy character_relations_update_owner on public.character_relations for update to authenticated using (owner_id=auth.uid() or public.is_admin()) with check (owner_id=auth.uid() or public.is_admin());
drop policy if exists character_relations_delete_owner on public.character_relations;
create policy character_relations_delete_owner on public.character_relations for delete to authenticated using (owner_id=auth.uid() or public.is_admin());

-- Social reads are limited to interactions on visible public characters; writes are self-only.
drop policy if exists likes_select_visible on public.likes;
create policy likes_select_visible on public.likes for select to anon, authenticated using (
  exists(select 1 from public.characters c where c.id=character_id and c.visibility='public' and c.status='published')
);
drop policy if exists likes_insert_self on public.likes;
create policy likes_insert_self on public.likes for insert to authenticated with check (user_id=auth.uid() and exists(select 1 from public.characters c where c.id=character_id and c.visibility='public' and c.status='published'));
drop policy if exists likes_delete_self on public.likes;
create policy likes_delete_self on public.likes for delete to authenticated using (user_id=auth.uid() or public.is_admin());

drop policy if exists favorites_select_self on public.favorites;
create policy favorites_select_self on public.favorites for select to authenticated using (user_id=auth.uid() or public.is_admin());
drop policy if exists favorites_insert_self on public.favorites;
create policy favorites_insert_self on public.favorites for insert to authenticated with check (user_id=auth.uid() and exists(select 1 from public.characters c where c.id=character_id and c.visibility='public' and c.status='published'));
drop policy if exists favorites_delete_self on public.favorites;
create policy favorites_delete_self on public.favorites for delete to authenticated using (user_id=auth.uid() or public.is_admin());

drop policy if exists follows_select_public on public.follows;
create policy follows_select_public on public.follows for select to anon, authenticated using (true);
drop policy if exists follows_insert_self on public.follows;
create policy follows_insert_self on public.follows for insert to authenticated with check (follower_id=auth.uid());
drop policy if exists follows_delete_self on public.follows;
create policy follows_delete_self on public.follows for delete to authenticated using (follower_id=auth.uid() or public.is_admin());

-- Comments: public visible comments on public characters; owners can manage their own comments.
drop policy if exists comments_select_visible on public.comments;
create policy comments_select_visible on public.comments for select to anon, authenticated using (
  (status='visible' and exists(select 1 from public.characters c where c.id=character_id and c.visibility='public' and c.status='published'))
  or author_id=auth.uid() or public.is_admin()
);
drop policy if exists comments_insert_self on public.comments;
create policy comments_insert_self on public.comments for insert to authenticated with check (
  author_id=auth.uid() and status='visible' and exists(select 1 from public.characters c where c.id=character_id and c.visibility='public' and c.status='published')
);
drop policy if exists comments_update_self on public.comments;
create policy comments_update_self on public.comments for update to authenticated using (author_id=auth.uid() or public.is_admin()) with check (author_id=auth.uid() or public.is_admin());
drop policy if exists comments_delete_self on public.comments;
create policy comments_delete_self on public.comments for delete to authenticated using (author_id=auth.uid() or public.is_admin());

drop policy if exists comment_likes_select_visible on public.comment_likes;
create policy comment_likes_select_visible on public.comment_likes for select to anon, authenticated using (
  exists(select 1 from public.comments cm join public.characters c on c.id=cm.character_id where cm.id=comment_id and cm.status='visible' and c.visibility='public' and c.status='published')
);
drop policy if exists comment_likes_insert_self on public.comment_likes;
create policy comment_likes_insert_self on public.comment_likes for insert to authenticated with check (user_id=auth.uid());
drop policy if exists comment_likes_delete_self on public.comment_likes;
create policy comment_likes_delete_self on public.comment_likes for delete to authenticated using (user_id=auth.uid() or public.is_admin());

-- Notifications are private to their recipient; only trusted triggers should create them.
drop policy if exists notifications_select_self on public.notifications;
create policy notifications_select_self on public.notifications for select to authenticated using (recipient_id=auth.uid());
drop policy if exists notifications_update_self on public.notifications;
create policy notifications_update_self on public.notifications for update to authenticated using (recipient_id=auth.uid()) with check (recipient_id=auth.uid());

-- Restrict direct table grants; RLS remains the row-level enforcement layer.
grant select on public.profiles, public.worlds, public.characters, public.character_images, public.character_relations, public.likes, public.follows, public.comments, public.comment_likes to anon, authenticated;
grant select, insert, update, delete on public.profiles, public.worlds, public.characters, public.character_images, public.character_relations, public.likes, public.favorites, public.follows, public.comments, public.comment_likes, public.notifications to authenticated;
