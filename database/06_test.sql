-- OtakuVerse v1 / Verification checklist and safe SQL sanity checks
-- Run after 01-05. These checks verify schema invariants; role-based RLS tests must be run
-- while authenticated as separate test accounts (see README.md).

do $$ begin
  if not exists (select 1 from information_schema.tables where table_schema='public' and table_name='characters') then raise exception 'characters table missing'; end if;
  if not exists (select 1 from pg_class where relname='characters' and relrowsecurity) then raise exception 'RLS is not enabled on characters'; end if;
  if not exists (select 1 from pg_constraint where conrelid='public.likes'::regclass and contype='p') then raise exception 'likes primary key missing'; end if;
  if not exists (select 1 from pg_constraint where conrelid='public.favorites'::regclass and contype='p') then raise exception 'favorites primary key missing'; end if;
  raise notice 'OtakuVerse schema sanity checks passed';
end $$;

-- Manual role-based test matrix (create two ordinary test users A and B):
-- [ ] anon can SELECT a public published character.
-- [ ] anon cannot SELECT a private character.
-- [ ] anon cannot INSERT/UPDATE/DELETE characters or social interactions.
-- [ ] user A can create and update A's own character.
-- [ ] user A cannot update or delete user B's character.
-- [ ] user A can like a public character once; duplicate like is rejected by PK.
-- [ ] user A cannot read user B's favorites or notifications.
-- [ ] user A cannot insert a notification for another recipient.
-- [ ] user A cannot upload into user B's Storage folder.
-- [ ] user B can browse public characters and visible comments without following A.
-- [ ] private character and private world are invisible to user B.
-- [ ] admin role assigned in trusted app_metadata can moderate according to admin policies.
