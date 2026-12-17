-- 0009: buckets de storage, políticas de storage.objects e publicação realtime

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types) VALUES ('avatars', 'avatars', false, NULL, NULL) ON CONFLICT (id) DO NOTHING;
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types) VALUES ('meeting-recordings', 'meeting-recordings', false, 41943040, NULL) ON CONFLICT (id) DO NOTHING;
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types) VALUES ('voice-recordings', 'voice-recordings', false, NULL, NULL) ON CONFLICT (id) DO NOTHING;
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types) VALUES ('whatsapp-media', 'whatsapp-media', false, NULL, NULL) ON CONFLICT (id) DO NOTHING;

CREATE POLICY "Avatars visíveis para quem está logado" ON storage.objects
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (((bucket_id = 'avatars'::text) AND (EXISTS ( SELECT 1
   FROM public.profiles dono
  WHERE (((dono.id)::text = (storage.foldername(objects.name))[1]) AND (dono.org_id = public.current_org_id()))))));
CREATE POLICY "Gravações: membro da organização lê" ON storage.objects
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (((bucket_id = 'meeting-recordings'::text) AND ((storage.foldername(name))[1] = (public.current_org_id())::text) AND (EXISTS ( SELECT 1
   FROM public.meeting_rooms r
  WHERE ((r.recording_path = objects.name) AND (r.org_id = public.current_org_id()))))));
CREATE POLICY "Usuários podem atualizar o próprio avatar" ON storage.objects
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING (((bucket_id = 'avatars'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)))
  WITH CHECK (((bucket_id = 'avatars'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)));
CREATE POLICY "Usuários podem enviar o próprio avatar" ON storage.objects
  AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK (((bucket_id = 'avatars'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)));
CREATE POLICY "Usuários podem remover o próprio avatar" ON storage.objects
  AS PERMISSIVE FOR DELETE TO authenticated
  USING (((bucket_id = 'avatars'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)));
CREATE POLICY voice_recordings_org_read ON storage.objects
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (((bucket_id = 'voice-recordings'::text) AND public.user_belongs_to_org(((storage.foldername(name))[1])::uuid)));
CREATE POLICY whatsapp_media_admin_delete ON storage.objects
  AS PERMISSIVE FOR DELETE TO authenticated
  USING (((bucket_id = 'whatsapp-media'::text) AND ((storage.foldername(name))[1] = (public.current_org_id())::text) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY whatsapp_media_org_read ON storage.objects
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (((bucket_id = 'whatsapp-media'::text) AND ((storage.foldername(name))[1] = (public.current_org_id())::text)));
CREATE POLICY whatsapp_media_org_write ON storage.objects
  AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK (((bucket_id = 'whatsapp-media'::text) AND ((storage.foldername(name))[1] = (public.current_org_id())::text)));

-- tabelas com atualização em tempo real

ALTER PUBLICATION supabase_realtime ADD TABLE public.appointments;
ALTER PUBLICATION supabase_realtime ADD TABLE public.calls;
ALTER PUBLICATION supabase_realtime ADD TABLE public.contacts;
ALTER PUBLICATION supabase_realtime ADD TABLE public.conversation_messages;
ALTER PUBLICATION supabase_realtime ADD TABLE public.conversations;
ALTER PUBLICATION supabase_realtime ADD TABLE public.deals;
ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;
