# OtakuVerse v1 SQL package

This package is a first backend foundation for an open-browsing OC community.

## Run order
1. `01_core_schema.sql`
2. `02_social_schema.sql`
3. `03_security_rls.sql`
4. `04_storage.sql`
5. `05_realtime.sql`
6. `06_test.sql`

Paste each file into Supabase Dashboard → SQL Editor → New query and run it in order. Review the SQL before production use and test with separate accounts.

## Important product/security notes
- Public browsing is allowed for published public profiles, characters, worlds, comments, and public interaction counts.
- Only authenticated users can create social interactions.
- Owners manage their own OC/world/profile content. Admin authority is read from trusted `auth.jwt()->app_metadata.role`; never let users write this field themselves.
- Private favorites and notifications are owner-only.
- Public and private images use separate Storage buckets. Never upload private images to the public bucket.
- Never put a Supabase `service_role` or `sb_secret_` key in browser code. Use only the publishable/anon key in frontend, with RLS enabled.
- This is a schema foundation, not a complete production release. It does not yet include reports/blocks/moderation tables, rate limiting, email workflows, account deletion workflows, search optimization, or full admin UI.

## Before production
1. Run the role-based checklist in `06_test.sql` using at least two ordinary accounts and one separately provisioned admin account.
2. Verify every frontend query matches the RLS rules.
3. Configure Auth email verification, redirect URLs, password policy, CAPTCHA/rate limits as appropriate.
4. Configure backups and storage lifecycle/quotas.
5. Add report/block/moderation workflows before opening unrestricted user-generated content to the public.
6. For private media, generate short-lived signed URLs after authorization; do not expose private bucket URLs.

## Known implementation boundary
`profiles` is automatically created when a new Supabase Auth user is inserted. The username is taken from `raw_user_meta_data.username` if supplied; otherwise a unique-looking fallback is generated. The app should collect and validate usernames and handle collisions.
