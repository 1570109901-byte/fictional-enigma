-- OtakuVerse v1 / Storage buckets and object policies
-- Private files must be stored in private-characters; public buckets are world-readable by design.

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values
 ('public-characters','public-characters',true,10485760,array['image/jpeg','image/png','image/webp','image/gif']),
 ('private-characters','private-characters',false,10485760,array['image/jpeg','image/png','image/webp','image/gif'])
on conflict (id) do update set public=excluded.public, file_size_limit=excluded.file_size_limit, allowed_mime_types=excluded.allowed_mime_types;

-- Expected path format: <auth.uid()>/<character_uuid>/<random_filename.ext>
drop policy if exists public_character_images_read on storage.objects;
create policy public_character_images_read on storage.objects for select to anon, authenticated
using (bucket_id='public-characters');

drop policy if exists public_character_images_upload_own on storage.objects;
create policy public_character_images_upload_own on storage.objects for insert to authenticated
with check (bucket_id='public-characters' and (storage.foldername(name))[1]=auth.uid()::text);

drop policy if exists public_character_images_update_own on storage.objects;
create policy public_character_images_update_own on storage.objects for update to authenticated
using (bucket_id='public-characters' and (storage.foldername(name))[1]=auth.uid()::text)
with check (bucket_id='public-characters' and (storage.foldername(name))[1]=auth.uid()::text);

drop policy if exists public_character_images_delete_own on storage.objects;
create policy public_character_images_delete_own on storage.objects for delete to authenticated
using (bucket_id='public-characters' and (storage.foldername(name))[1]=auth.uid()::text);

drop policy if exists private_character_images_read_own on storage.objects;
create policy private_character_images_read_own on storage.objects for select to authenticated
using (bucket_id='private-characters' and (storage.foldername(name))[1]=auth.uid()::text);

drop policy if exists private_character_images_upload_own on storage.objects;
create policy private_character_images_upload_own on storage.objects for insert to authenticated
with check (bucket_id='private-characters' and (storage.foldername(name))[1]=auth.uid()::text);

drop policy if exists private_character_images_update_own on storage.objects;
create policy private_character_images_update_own on storage.objects for update to authenticated
using (bucket_id='private-characters' and (storage.foldername(name))[1]=auth.uid()::text)
with check (bucket_id='private-characters' and (storage.foldername(name))[1]=auth.uid()::text);

drop policy if exists private_character_images_delete_own on storage.objects;
create policy private_character_images_delete_own on storage.objects for delete to authenticated
using (bucket_id='private-characters' and (storage.foldername(name))[1]=auth.uid()::text);
