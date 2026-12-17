-- 0007: Row Level Security e políticas de todas as tabelas

ALTER TABLE public.activities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.agent_action_runs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_knowledge_faqs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_knowledge_objections ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_messaging_config ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_prompt_versions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_source_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.api_keys ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.api_keys_registry ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.api_rate_limits ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.api_request_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.appointments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.assistente_conversas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.assistente_uso ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.automation_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.automations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.calendar_integrations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.calendar_oauth_states ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.calls ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.campaign_recipients ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.campaigns ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.capture_forms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.channel_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.channel_distribution_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.companies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.contact_group_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.contact_groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.contact_merges ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.contact_tags ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.contacts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.conversation_imports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.conversation_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.crm_connections ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.crm_oauth_states ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cron_dispatchers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.custom_field_definitions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.deal_products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.deal_tags ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.deals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.email_connections ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.email_sequence_enrollments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.email_sequence_steps ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.email_sequences ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.email_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.email_templates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.emails ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.erp_integration_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.erp_webhook_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.evolution_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.followup_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.followup_executions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.followup_steps ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.google_oauth_tokens ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.import_rows ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.imports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.integration_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.integration_sandbox_captures ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.integration_sandbox_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invites ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.knowledge_chunks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.knowledge_documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.knowledge_facts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lead_score_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lead_scoring_rules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.library_templates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.loss_reasons ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.meeting_playbooks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.meeting_rooms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.meeting_transcripts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messaging_config ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.meta_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notification_deliveries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notification_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notification_templates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.nps_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.nps_responses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.onboarding_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.organizations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.phone_numbers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pipeline_stages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pipelines ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_config ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.quick_replies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sales_goals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.scheduled_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.scheduling_policies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.setup_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sla_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subido_feed_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tags ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.team_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.teams ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tracking_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.unanswered_questions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.voice_agents ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.voice_campaign_contacts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.voice_campaigns ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.webhook_deliveries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.webhook_endpoints ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.webhook_inbound_keys ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.webhook_inbound_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.whatsapp_inbound_queue ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.whatsapp_template_drafts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.zernio_configs ENABLE ROW LEVEL SECURITY;


-- activities
CREATE POLICY carteira_do_gerente ON public.activities
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.do_meu_time(user_id) OR public.ve_contato_do_time(contact_id) OR public.ve_negocio_do_time(deal_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.do_meu_time(user_id) OR public.ve_contato_do_time(contact_id) OR public.ve_negocio_do_time(deal_id)));
CREATE POLICY carteira_do_vendedor ON public.activities
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR (user_id = auth.uid()) OR public.ve_contato(contact_id) OR public.ve_negocio(deal_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.pode_ligar(contact_id, deal_id, NULL::uuid, (user_id = auth.uid()))));
CREATE POLICY org_members_all ON public.activities
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- agent_action_runs
CREATE POLICY agent_action_runs_read ON public.agent_action_runs
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));
CREATE POLICY carteira_do_gerente ON public.agent_action_runs
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id) OR public.ve_conversa_do_time(conversation_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id) OR public.ve_conversa_do_time(conversation_id)));
CREATE POLICY carteira_do_vendedor ON public.agent_action_runs
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id) OR public.ve_conversa(conversation_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id) OR public.ve_conversa(conversation_id)));

-- ai_knowledge_faqs
CREATE POLICY ai_knowledge_faqs_admin_delete ON public.ai_knowledge_faqs
  AS PERMISSIVE FOR DELETE TO authenticated
  USING (public.org_admin(org_id));
CREATE POLICY ai_knowledge_faqs_admin_insert ON public.ai_knowledge_faqs
  AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY ai_knowledge_faqs_admin_update ON public.ai_knowledge_faqs
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING (public.org_admin(org_id))
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY ai_knowledge_faqs_select ON public.ai_knowledge_faqs
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- ai_knowledge_objections
CREATE POLICY ai_knowledge_objections_admin_delete ON public.ai_knowledge_objections
  AS PERMISSIVE FOR DELETE TO authenticated
  USING (public.org_admin(org_id));
CREATE POLICY ai_knowledge_objections_admin_insert ON public.ai_knowledge_objections
  AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY ai_knowledge_objections_admin_update ON public.ai_knowledge_objections
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING (public.org_admin(org_id))
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY ai_knowledge_objections_select ON public.ai_knowledge_objections
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- ai_messaging_config
CREATE POLICY ai_messaging_config_admin_delete ON public.ai_messaging_config
  AS PERMISSIVE FOR DELETE TO authenticated
  USING (public.org_admin(org_id));
CREATE POLICY ai_messaging_config_admin_insert ON public.ai_messaging_config
  AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY ai_messaging_config_admin_update ON public.ai_messaging_config
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING (public.org_admin(org_id))
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY ai_messaging_config_select ON public.ai_messaging_config
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- ai_prompt_versions
CREATE POLICY org_members_all ON public.ai_prompt_versions
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- ai_source_profiles
CREATE POLICY ai_source_profiles_org ON public.ai_source_profiles
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- api_keys
CREATE POLICY api_keys_admin_update ON public.api_keys
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY api_keys_org_read ON public.api_keys
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));
CREATE POLICY org_admins_all ON public.api_keys
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)))
  WITH CHECK ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));

-- api_keys_registry
CREATE POLICY "Org members can see which keys exist" ON public.api_keys_registry
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));
CREATE POLICY "Users manage own keys" ON public.api_keys_registry
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((auth.uid() = user_id))
  WITH CHECK ((auth.uid() = user_id));

-- api_request_logs
CREATE POLICY api_request_logs_org_read ON public.api_request_logs
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- appointments
CREATE POLICY appointments_org ON public.appointments
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));
CREATE POLICY carteira_do_gerente ON public.appointments
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.do_meu_time(owner_id) OR public.do_meu_time(created_by) OR public.ve_contato_do_time(contact_id) OR public.ve_negocio_do_time(deal_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.do_meu_time(owner_id) OR public.do_meu_time(created_by) OR public.ve_contato_do_time(contact_id) OR public.ve_negocio_do_time(deal_id)));
CREATE POLICY carteira_do_vendedor ON public.appointments
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR (owner_id = auth.uid()) OR (created_by = auth.uid()) OR public.ve_contato(contact_id) OR public.ve_negocio(deal_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.pode_ligar(contact_id, deal_id, conversation_id, ((owner_id = auth.uid()) OR (created_by = auth.uid())))));

-- assistente_conversas
CREATE POLICY assistente_conversas_proprias ON public.assistente_conversas
  AS PERMISSIVE FOR ALL TO authenticated
  USING (((user_id = auth.uid()) AND (org_id = public.current_org_id())))
  WITH CHECK (((user_id = auth.uid()) AND (org_id = public.current_org_id())));

-- assistente_uso
CREATE POLICY assistente_uso_proprio ON public.assistente_uso
  AS PERMISSIVE FOR SELECT TO authenticated
  USING ((user_id = auth.uid()));

-- audit_logs
CREATE POLICY audit_admin_read ON public.audit_logs
  AS PERMISSIVE FOR SELECT TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY audit_member_insert ON public.audit_logs
  AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK (public.user_belongs_to_org(org_id));

-- automation_logs
CREATE POLICY org_members_all ON public.automation_logs
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- automations
CREATE POLICY org_members_all ON public.automations
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- calendar_integrations
CREATE POLICY calendar_integrations_own ON public.calendar_integrations
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING ((user_id = auth.uid()))
  WITH CHECK ((user_id = auth.uid()));
CREATE POLICY calendar_integrations_read ON public.calendar_integrations
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (((user_id = auth.uid()) OR (public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role))));

-- calls
CREATE POLICY calls_org ON public.calls
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));
CREATE POLICY carteira_do_gerente ON public.calls
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.do_meu_time(created_by) OR public.ve_contato_do_time(contact_id) OR public.ve_negocio_do_time(deal_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.do_meu_time(created_by) OR public.ve_contato_do_time(contact_id) OR public.ve_negocio_do_time(deal_id)));
CREATE POLICY carteira_do_vendedor ON public.calls
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR (created_by = auth.uid()) OR public.ve_contato(contact_id) OR public.ve_negocio(deal_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.pode_ligar(contact_id, deal_id, NULL::uuid, (created_by = auth.uid()))));

-- campaign_recipients
CREATE POLICY carteira_do_gerente ON public.campaign_recipients
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id)));
CREATE POLICY carteira_do_vendedor ON public.campaign_recipients
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id)));
CREATE POLICY org_members_all ON public.campaign_recipients
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- campaigns
CREATE POLICY org_members_all ON public.campaigns
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- capture_forms
CREATE POLICY capture_forms_admin_delete ON public.capture_forms
  AS PERMISSIVE FOR DELETE TO authenticated
  USING (public.org_admin(org_id));
CREATE POLICY capture_forms_admin_insert ON public.capture_forms
  AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY capture_forms_admin_update ON public.capture_forms
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING (public.org_admin(org_id))
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY capture_forms_select ON public.capture_forms
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- channel_accounts
CREATE POLICY channel_accounts_admin_write ON public.channel_accounts
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.org_admin(org_id))
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY channel_accounts_select ON public.channel_accounts
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- channel_distribution_configs
CREATE POLICY channel_dist_admin_all ON public.channel_distribution_configs
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)))
  WITH CHECK ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY channel_dist_read ON public.channel_distribution_configs
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- companies
CREATE POLICY org_members_all ON public.companies
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- contact_group_members
CREATE POLICY carteira_do_gerente ON public.contact_group_members
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id)));
CREATE POLICY carteira_do_vendedor ON public.contact_group_members
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id)));
CREATE POLICY group_members_via_group ON public.contact_group_members
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((EXISTS ( SELECT 1
   FROM public.contact_groups g
  WHERE ((g.id = contact_group_members.group_id) AND public.user_belongs_to_org(g.org_id)))))
  WITH CHECK ((EXISTS ( SELECT 1
   FROM public.contact_groups g
  WHERE ((g.id = contact_group_members.group_id) AND public.user_belongs_to_org(g.org_id)))));

-- contact_groups
CREATE POLICY org_members_all ON public.contact_groups
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- contact_merges
CREATE POLICY contact_merges_org ON public.contact_merges
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- contact_tags
CREATE POLICY carteira_do_gerente ON public.contact_tags
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id)));
CREATE POLICY carteira_do_vendedor ON public.contact_tags
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id)));
CREATE POLICY contact_tags_via_contact ON public.contact_tags
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((EXISTS ( SELECT 1
   FROM public.contacts c
  WHERE ((c.id = contact_tags.contact_id) AND public.user_belongs_to_org(c.org_id)))))
  WITH CHECK ((EXISTS ( SELECT 1
   FROM public.contacts c
  WHERE ((c.id = contact_tags.contact_id) AND public.user_belongs_to_org(c.org_id)))));

-- contacts
CREATE POLICY carteira_do_gerente ON public.contacts
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR (owner_id IS NULL) OR public.do_meu_time(owner_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR (owner_id IS NULL) OR public.do_meu_time(owner_id)));
CREATE POLICY carteira_do_vendedor ON public.contacts
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR (owner_id = auth.uid())))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR (owner_id = auth.uid())));
CREATE POLICY org_members_all ON public.contacts
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- conversation_imports
CREATE POLICY imports_admin ON public.conversation_imports
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));

-- conversation_messages
CREATE POLICY carteira_do_gerente ON public.conversation_messages
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_conversa_do_time(conversation_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_conversa_do_time(conversation_id)));
CREATE POLICY carteira_do_vendedor ON public.conversation_messages
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_conversa(conversation_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_conversa(conversation_id)));
CREATE POLICY org_members_all ON public.conversation_messages
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- conversations
CREATE POLICY carteira_do_gerente ON public.conversations
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_conversa_do_time(id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR
CASE
    WHEN (assigned_to IS NOT NULL) THEN (public.do_meu_time(assigned_to) OR public.ve_contato_do_time(contact_id))
    ELSE ((contact_id IS NULL) OR public.ve_contato_do_time(contact_id))
END));
CREATE POLICY carteira_do_vendedor ON public.conversations
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR (assigned_to = auth.uid()) OR public.ve_contato(contact_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR (assigned_to = auth.uid()) OR public.ve_contato(contact_id)));
CREATE POLICY org_members_all ON public.conversations
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- crm_connections
CREATE POLICY crm_connections_admin_delete ON public.crm_connections
  AS PERMISSIVE FOR DELETE TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY crm_connections_admin_insert ON public.crm_connections
  AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY crm_connections_admin_update ON public.crm_connections
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)))
  WITH CHECK ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY crm_connections_read ON public.crm_connections
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- custom_field_definitions
CREATE POLICY org_members_all ON public.custom_field_definitions
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- deal_products
CREATE POLICY carteira_do_gerente ON public.deal_products
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_negocio_do_time(deal_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_negocio_do_time(deal_id)));
CREATE POLICY carteira_do_vendedor ON public.deal_products
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_negocio(deal_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_negocio(deal_id)));
CREATE POLICY deal_products_via_deal ON public.deal_products
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((EXISTS ( SELECT 1
   FROM public.deals d
  WHERE ((d.id = deal_products.deal_id) AND public.user_belongs_to_org(d.org_id)))))
  WITH CHECK ((EXISTS ( SELECT 1
   FROM public.deals d
  WHERE ((d.id = deal_products.deal_id) AND public.user_belongs_to_org(d.org_id)))));

-- deal_tags
CREATE POLICY carteira_do_gerente ON public.deal_tags
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_negocio_do_time(deal_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_negocio_do_time(deal_id)));
CREATE POLICY carteira_do_vendedor ON public.deal_tags
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_negocio(deal_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_negocio(deal_id)));
CREATE POLICY deal_tags_via_deal ON public.deal_tags
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((EXISTS ( SELECT 1
   FROM public.deals d
  WHERE ((d.id = deal_tags.deal_id) AND public.user_belongs_to_org(d.org_id)))))
  WITH CHECK ((EXISTS ( SELECT 1
   FROM public.deals d
  WHERE ((d.id = deal_tags.deal_id) AND public.user_belongs_to_org(d.org_id)))));

-- deals
CREATE POLICY carteira_do_gerente ON public.deals
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_negocio_do_time(id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR
CASE
    WHEN (owner_id IS NOT NULL) THEN (public.do_meu_time(owner_id) OR public.ve_contato_do_time(contact_id))
    ELSE ((contact_id IS NULL) OR public.ve_contato_do_time(contact_id))
END));
CREATE POLICY carteira_do_vendedor ON public.deals
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR (owner_id = auth.uid()) OR public.ve_contato(contact_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.pode_ligar(contact_id, NULL::uuid, NULL::uuid, (owner_id = auth.uid()))));
CREATE POLICY org_members_all ON public.deals
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- email_connections
CREATE POLICY own_email_connection ON public.email_connections
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((user_id = auth.uid()))
  WITH CHECK (((user_id = auth.uid()) AND public.user_belongs_to_org(org_id)));

-- email_sequence_enrollments
CREATE POLICY carteira_do_gerente ON public.email_sequence_enrollments
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id)));
CREATE POLICY carteira_do_vendedor ON public.email_sequence_enrollments
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id)));
CREATE POLICY org_members_all ON public.email_sequence_enrollments
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- email_sequence_steps
CREATE POLICY org_members_all ON public.email_sequence_steps
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- email_sequences
CREATE POLICY org_members_all ON public.email_sequences
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- email_settings
CREATE POLICY email_settings_admin_delete ON public.email_settings
  AS PERMISSIVE FOR DELETE TO authenticated
  USING (public.org_admin(org_id));
CREATE POLICY email_settings_admin_insert ON public.email_settings
  AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY email_settings_admin_update ON public.email_settings
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING (public.org_admin(org_id))
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY email_settings_select ON public.email_settings
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- email_templates
CREATE POLICY org_members_all ON public.email_templates
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- emails
CREATE POLICY carteira_do_gerente ON public.emails
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.do_meu_time(user_id) OR public.ve_contato_do_time(contact_id) OR public.ve_negocio_do_time(deal_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.do_meu_time(user_id) OR public.ve_contato_do_time(contact_id) OR public.ve_negocio_do_time(deal_id)));
CREATE POLICY carteira_do_vendedor ON public.emails
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR (user_id = auth.uid()) OR public.ve_contato(contact_id) OR public.ve_negocio(deal_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.pode_ligar(contact_id, deal_id, NULL::uuid, (user_id = auth.uid()))));
CREATE POLICY org_members_all ON public.emails
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- erp_integration_configs
CREATE POLICY erp_config_admin ON public.erp_integration_configs
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));

-- erp_webhook_logs
CREATE POLICY erp_logs_admin ON public.erp_webhook_logs
  AS PERMISSIVE FOR SELECT TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));

-- evolution_configs
CREATE POLICY org_admins_all ON public.evolution_configs
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)))
  WITH CHECK ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));

-- followup_configs
CREATE POLICY org_members_all ON public.followup_configs
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- followup_executions
CREATE POLICY carteira_do_gerente ON public.followup_executions
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_conversa_do_time(conversation_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_conversa_do_time(conversation_id)));
CREATE POLICY carteira_do_vendedor ON public.followup_executions
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_conversa(conversation_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_conversa(conversation_id)));
CREATE POLICY org_members_all ON public.followup_executions
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- followup_steps
CREATE POLICY org_members_all ON public.followup_steps
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- google_oauth_tokens
CREATE POLICY own_google_token ON public.google_oauth_tokens
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((user_id = auth.uid()))
  WITH CHECK ((user_id = auth.uid()));

-- import_rows
CREATE POLICY import_rows_org ON public.import_rows
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- imports
CREATE POLICY imports_admin_delete ON public.imports
  AS PERMISSIVE FOR DELETE TO authenticated
  USING (public.org_admin(org_id));
CREATE POLICY imports_admin_insert ON public.imports
  AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY imports_admin_update ON public.imports
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING (public.org_admin(org_id))
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY imports_select ON public.imports
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- integration_configs
CREATE POLICY org_admins_all ON public.integration_configs
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)))
  WITH CHECK ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));

-- integration_sandbox_captures
CREATE POLICY sandbox_captures_admin_delete ON public.integration_sandbox_captures
  AS PERMISSIVE FOR DELETE TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY sandbox_captures_admin_select ON public.integration_sandbox_captures
  AS PERMISSIVE FOR SELECT TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));

-- integration_sandbox_sessions
CREATE POLICY sandbox_sessions_admin ON public.integration_sandbox_sessions
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)))
  WITH CHECK ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));

-- invites
CREATE POLICY "Admins manage invites" ON public.invites
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.has_role(auth.uid(), 'admin'::public.app_role))
  WITH CHECK (public.has_role(auth.uid(), 'admin'::public.app_role));

-- knowledge_chunks
CREATE POLICY knowledge_chunks_org ON public.knowledge_chunks
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- knowledge_documents
CREATE POLICY knowledge_documents_admin_delete ON public.knowledge_documents
  AS PERMISSIVE FOR DELETE TO authenticated
  USING (public.org_admin(org_id));
CREATE POLICY knowledge_documents_admin_insert ON public.knowledge_documents
  AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY knowledge_documents_admin_update ON public.knowledge_documents
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING (public.org_admin(org_id))
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY knowledge_documents_select ON public.knowledge_documents
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- knowledge_facts
CREATE POLICY knowledge_facts_admin_delete ON public.knowledge_facts
  AS PERMISSIVE FOR DELETE TO authenticated
  USING (public.org_admin(org_id));
CREATE POLICY knowledge_facts_admin_insert ON public.knowledge_facts
  AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY knowledge_facts_admin_update ON public.knowledge_facts
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING (public.org_admin(org_id))
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY knowledge_facts_select ON public.knowledge_facts
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- lead_score_history
CREATE POLICY carteira_do_gerente ON public.lead_score_history
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id)));
CREATE POLICY carteira_do_vendedor ON public.lead_score_history
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id)));
CREATE POLICY org_members_all ON public.lead_score_history
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- lead_scoring_rules
CREATE POLICY org_members_all ON public.lead_scoring_rules
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- library_templates
CREATE POLICY library_templates_read ON public.library_templates
  AS PERMISSIVE FOR SELECT TO authenticated
  USING ((is_active = true));

-- loss_reasons
CREATE POLICY org_members_all ON public.loss_reasons
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- meeting_playbooks
CREATE POLICY "Playbooks: admin altera" ON public.meeting_playbooks
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)))
  WITH CHECK ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY "Playbooks: admin apaga" ON public.meeting_playbooks
  AS PERMISSIVE FOR DELETE TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY "Playbooks: admin cria" ON public.meeting_playbooks
  AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role) AND ((created_by IS NULL) OR (created_by = auth.uid()))));
CREATE POLICY "Playbooks: membro da organização lê" ON public.meeting_playbooks
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- meeting_rooms
CREATE POLICY "Salas: membro da organização lê" ON public.meeting_rooms
  AS PERMISSIVE FOR SELECT TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND ((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR (host_user_id = auth.uid()) OR public.ve_contato(contact_id) OR public.ve_negocio(deal_id) OR ((appointment_id IS NOT NULL) AND (EXISTS ( SELECT 1
   FROM public.appointments a
  WHERE (a.id = meeting_rooms.appointment_id)))))));

-- meeting_transcripts
CREATE POLICY "Transcrições: membro da organização lê" ON public.meeting_transcripts
  AS PERMISSIVE FOR SELECT TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND (EXISTS ( SELECT 1
   FROM public.meeting_rooms r
  WHERE (r.id = meeting_transcripts.meeting_room_id)))));

-- messaging_config
CREATE POLICY org_admins_write ON public.messaging_config
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.org_admin(org_id))
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY org_members_select ON public.messaging_config
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- meta_configs
CREATE POLICY org_admins_all ON public.meta_configs
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)))
  WITH CHECK ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));

-- notification_deliveries
CREATE POLICY notification_deliveries_own ON public.notification_deliveries
  AS PERMISSIVE FOR SELECT TO authenticated
  USING ((auth.uid() = user_id));

-- notification_preferences
CREATE POLICY own_notification_prefs ON public.notification_preferences
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((user_id = auth.uid()))
  WITH CHECK (((user_id = auth.uid()) AND public.user_belongs_to_org(org_id)));

-- notification_templates
CREATE POLICY notification_templates_org ON public.notification_templates
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- notifications
CREATE POLICY own_notifications ON public.notifications
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((user_id = auth.uid()))
  WITH CHECK (((user_id = auth.uid()) AND public.user_belongs_to_org(org_id)));

-- nps_configs
CREATE POLICY nps_configs_org ON public.nps_configs
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- nps_responses
CREATE POLICY carteira_do_gerente ON public.nps_responses
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id) OR public.ve_conversa_do_time(conversation_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id) OR public.ve_conversa_do_time(conversation_id)));
CREATE POLICY carteira_do_vendedor ON public.nps_responses
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id) OR public.ve_conversa(conversation_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id) OR public.ve_conversa(conversation_id)));
CREATE POLICY nps_responses_org ON public.nps_responses
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- onboarding_progress
CREATE POLICY "Users manage own onboarding" ON public.onboarding_progress
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((auth.uid() = user_id))
  WITH CHECK ((auth.uid() = user_id));

-- organizations
CREATE POLICY org_admins_update ON public.organizations
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING ((public.user_belongs_to_org(id) AND public.has_role(auth.uid(), 'admin'::public.app_role)))
  WITH CHECK ((public.user_belongs_to_org(id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY org_members_read ON public.organizations
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(id));

-- phone_numbers
CREATE POLICY phone_numbers_admin ON public.phone_numbers
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)))
  WITH CHECK ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY phone_numbers_read ON public.phone_numbers
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- pipeline_stages
CREATE POLICY org_members_all ON public.pipeline_stages
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- pipelines
CREATE POLICY org_members_all ON public.pipelines
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- products
CREATE POLICY org_members_all ON public.products
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- profiles
CREATE POLICY "Admins read all profiles" ON public.profiles
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.has_role(auth.uid(), 'admin'::public.app_role));
CREATE POLICY "Admins update all profiles" ON public.profiles
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING (public.has_role(auth.uid(), 'admin'::public.app_role))
  WITH CHECK (public.has_role(auth.uid(), 'admin'::public.app_role));
CREATE POLICY "Users insert own pending profile" ON public.profiles
  AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK (((auth.uid() = id) AND (is_approved = false) AND (org_id IS NULL) AND (crm_role IS NULL) AND (manager_id IS NULL)));
CREATE POLICY "Users read own profile" ON public.profiles
  AS PERMISSIVE FOR SELECT TO authenticated
  USING ((auth.uid() = id));
CREATE POLICY "Users update own profile" ON public.profiles
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING ((auth.uid() = id))
  WITH CHECK ((auth.uid() = id));

-- project_config
CREATE POLICY "Admins read config" ON public.project_config
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.has_role(auth.uid(), 'admin'::public.app_role));
CREATE POLICY "Admins update config" ON public.project_config
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING (public.has_role(auth.uid(), 'admin'::public.app_role));

-- quick_replies
CREATE POLICY quick_replies_org ON public.quick_replies
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- sales_goals
CREATE POLICY org_members_all ON public.sales_goals
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- scheduled_messages
CREATE POLICY carteira_do_gerente ON public.scheduled_messages
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.do_meu_time(created_by) OR public.ve_contato_do_time(contact_id) OR public.ve_conversa_do_time(conversation_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.do_meu_time(created_by) OR public.ve_contato_do_time(contact_id) OR public.ve_conversa_do_time(conversation_id)));
CREATE POLICY carteira_do_vendedor ON public.scheduled_messages
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR (created_by = auth.uid()) OR public.ve_contato(contact_id) OR public.ve_conversa(conversation_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.pode_ligar(contact_id, deal_id, conversation_id, (created_by = auth.uid()))));
CREATE POLICY scheduled_messages_org ON public.scheduled_messages
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- scheduling_policies
CREATE POLICY scheduling_policies_admin ON public.scheduling_policies
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)))
  WITH CHECK ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY scheduling_policies_read ON public.scheduling_policies
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- setup_progress
CREATE POLICY setup_progress_own_org ON public.setup_progress
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- sla_configs
CREATE POLICY sla_configs_org ON public.sla_configs
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- subido_feed_settings
CREATE POLICY "subido feed: admin da empresa altera" ON public.subido_feed_settings
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING (public.org_admin(org_id))
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY "subido feed: admin da empresa cria" ON public.subido_feed_settings
  AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY "subido feed: admin da empresa lê" ON public.subido_feed_settings
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.org_admin(org_id));

-- tags
CREATE POLICY org_members_all ON public.tags
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- team_members
CREATE POLICY team_members_via_team ON public.team_members
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((EXISTS ( SELECT 1
   FROM public.teams t
  WHERE ((t.id = team_members.team_id) AND public.user_belongs_to_org(t.org_id)))))
  WITH CHECK ((EXISTS ( SELECT 1
   FROM public.teams t
  WHERE ((t.id = team_members.team_id) AND public.user_belongs_to_org(t.org_id)))));

-- teams
CREATE POLICY org_members_all ON public.teams
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- tracking_events
CREATE POLICY carteira_do_gerente ON public.tracking_events
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id)));
CREATE POLICY carteira_do_vendedor ON public.tracking_events
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id)));
CREATE POLICY org_members_all ON public.tracking_events
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- unanswered_questions
CREATE POLICY carteira_do_gerente ON public.unanswered_questions
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id) OR public.ve_conversa_do_time(conversation_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id) OR public.ve_conversa_do_time(conversation_id)));
CREATE POLICY carteira_do_vendedor ON public.unanswered_questions
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id) OR public.ve_conversa(conversation_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id) OR public.ve_conversa(conversation_id)));
CREATE POLICY unanswered_questions_admin_delete ON public.unanswered_questions
  AS PERMISSIVE FOR DELETE TO authenticated
  USING (public.org_admin(org_id));
CREATE POLICY unanswered_questions_admin_insert ON public.unanswered_questions
  AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY unanswered_questions_admin_update ON public.unanswered_questions
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING (public.org_admin(org_id))
  WITH CHECK (public.org_admin(org_id));
CREATE POLICY unanswered_questions_select ON public.unanswered_questions
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- user_roles
CREATE POLICY "Admins manage roles" ON public.user_roles
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.has_role(auth.uid(), 'admin'::public.app_role));
CREATE POLICY "Users read own role" ON public.user_roles
  AS PERMISSIVE FOR SELECT TO authenticated
  USING ((auth.uid() = user_id));

-- voice_agents
CREATE POLICY voice_agents_admin ON public.voice_agents
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)))
  WITH CHECK ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY voice_agents_read ON public.voice_agents
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- voice_campaign_contacts
CREATE POLICY carteira_do_gerente ON public.voice_campaign_contacts
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_contato_do_time(contact_id)));
CREATE POLICY carteira_do_vendedor ON public.voice_campaign_contacts
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_contato(contact_id)));
CREATE POLICY voice_campaign_contacts_admin_delete ON public.voice_campaign_contacts
  AS PERMISSIVE FOR DELETE TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY voice_campaign_contacts_admin_insert ON public.voice_campaign_contacts
  AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY voice_campaign_contacts_admin_update ON public.voice_campaign_contacts
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY voice_campaign_contacts_select ON public.voice_campaign_contacts
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- voice_campaigns
CREATE POLICY voice_campaigns_admin_delete ON public.voice_campaigns
  AS PERMISSIVE FOR DELETE TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY voice_campaigns_admin_insert ON public.voice_campaigns
  AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY voice_campaigns_admin_update ON public.voice_campaigns
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY voice_campaigns_select ON public.voice_campaigns
  AS PERMISSIVE FOR SELECT TO authenticated
  USING (public.user_belongs_to_org(org_id));

-- webhook_deliveries
CREATE POLICY webhook_deliveries_admin_delete ON public.webhook_deliveries
  AS PERMISSIVE FOR DELETE TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY webhook_deliveries_admin_select ON public.webhook_deliveries
  AS PERMISSIVE FOR SELECT TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));

-- webhook_endpoints
CREATE POLICY webhook_endpoints_admin ON public.webhook_endpoints
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)))
  WITH CHECK ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));

-- webhook_inbound_keys
CREATE POLICY webhook_keys_admin_delete ON public.webhook_inbound_keys
  AS PERMISSIVE FOR DELETE TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY webhook_keys_admin_select ON public.webhook_inbound_keys
  AS PERMISSIVE FOR SELECT TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY webhook_keys_admin_update ON public.webhook_inbound_keys
  AS PERMISSIVE FOR UPDATE TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)))
  WITH CHECK ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));

-- webhook_inbound_logs
CREATE POLICY webhook_inbound_logs_admin_delete ON public.webhook_inbound_logs
  AS PERMISSIVE FOR DELETE TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
CREATE POLICY webhook_inbound_logs_admin_select ON public.webhook_inbound_logs
  AS PERMISSIVE FOR SELECT TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));

-- whatsapp_inbound_queue
CREATE POLICY carteira_do_gerente ON public.whatsapp_inbound_queue
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_conversa_do_time(conversation_id)))
  WITH CHECK (((NOT ( SELECT public.e_gerente() AS e_gerente)) OR public.ve_conversa_do_time(conversation_id)));
CREATE POLICY carteira_do_vendedor ON public.whatsapp_inbound_queue
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_conversa(conversation_id)))
  WITH CHECK (((NOT ( SELECT public.carteira_restrita() AS carteira_restrita)) OR public.ve_conversa(conversation_id)));
CREATE POLICY org_members_all ON public.whatsapp_inbound_queue
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- whatsapp_template_drafts
CREATE POLICY whatsapp_template_drafts_org ON public.whatsapp_template_drafts
  AS PERMISSIVE FOR ALL TO authenticated
  USING (public.user_belongs_to_org(org_id))
  WITH CHECK (public.user_belongs_to_org(org_id));

-- zernio_configs
CREATE POLICY org_admins_all ON public.zernio_configs
  AS PERMISSIVE FOR ALL TO authenticated
  USING ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)))
  WITH CHECK ((public.user_belongs_to_org(org_id) AND public.has_role(auth.uid(), 'admin'::public.app_role)));
