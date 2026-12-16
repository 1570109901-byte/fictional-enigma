-- OtakuVerse v1 / Realtime publication
-- Realtime events are still subject to table RLS. Keep subscriptions narrow in the client.

do $$ begin
  alter publication supabase_realtime add table public.likes;
exception when duplicate_object then null; when undefined_object then raise notice 'supabase_realtime publication not found; enable Realtime in Supabase dashboard after schema setup.';
end $$;
do $$ begin
  alter publication supabase_realtime add table public.comments;
exception when duplicate_object then null; when undefined_object then raise notice 'supabase_realtime publication not found; enable Realtime in Supabase dashboard after schema setup.';
end $$;
do $$ begin
  alter publication supabase_realtime add table public.follows;
exception when duplicate_object then null; when undefined_object then raise notice 'supabase_realtime publication not found; enable Realtime in Supabase dashboard after schema setup.';
end $$;
do $$ begin
  alter publication supabase_realtime add table public.notifications;
exception when duplicate_object then null; when undefined_object then raise notice 'supabase_realtime publication not found; enable Realtime in Supabase dashboard after schema setup.';
end $$;

-- Recommended client subscription rules:
-- 1) Public feed: query public.characters with visibility='public' and status='published'.
-- 2) Private notifications: subscribe only to notifications filtered recipient_id=auth.uid().
-- 3) Do not subscribe every visitor to all rows of every social table.
-- 4) For larger scale, prefer private Broadcast channels with authorization policies.
