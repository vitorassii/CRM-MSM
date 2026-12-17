-- 0002: tabelas (colunas). Defaults, constraints e chaves vêm em 0004, depois das funções.

CREATE TABLE public.activities (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  type public.activity_type NOT NULL,
  title text NOT NULL,
  body text,
  contact_id uuid,
  deal_id uuid,
  company_id uuid,
  user_id uuid,
  due_date timestamp with time zone,
  completed_at timestamp with time zone,
  created_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL,
  import_id uuid
);

CREATE TABLE public.agent_action_runs (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  conversation_id uuid,
  contact_id uuid,
  source_message_id uuid,
  action_key text NOT NULL,
  idempotency_key text NOT NULL,
  input jsonb NOT NULL,
  output jsonb,
  status text NOT NULL,
  error_code text,
  started_at timestamp with time zone NOT NULL,
  finished_at timestamp with time zone
);

CREATE TABLE public.ai_knowledge_faqs (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  question text NOT NULL,
  answer text NOT NULL,
  "order" integer NOT NULL,
  created_at timestamp with time zone NOT NULL,
  from_template_id uuid,
  fts tsvector GENERATED ALWAYS AS (to_tsvector('portuguese'::regconfig, ((question || ' '::text) || answer))) STORED,
  is_demo boolean NOT NULL
);

CREATE TABLE public.ai_knowledge_objections (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  objection text NOT NULL,
  response text NOT NULL,
  "order" integer NOT NULL,
  created_at timestamp with time zone NOT NULL,
  from_template_id uuid,
  fts tsvector GENERATED ALWAYS AS (to_tsvector('portuguese'::regconfig, ((objection || ' '::text) || response))) STORED,
  is_demo boolean NOT NULL
);

CREATE TABLE public.ai_messaging_config (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  is_active boolean NOT NULL,
  agent_name text NOT NULL,
  agent_tone text NOT NULL,
  agent_objective text NOT NULL,
  system_prompt text NOT NULL,
  prompt_version integer NOT NULL,
  fallback_message text NOT NULL,
  context_window_size integer NOT NULL,
  response_delay_ms integer NOT NULL,
  cooldown_ms integer NOT NULL,
  max_ai_turns_before_human integer NOT NULL,
  working_hours jsonb NOT NULL,
  human_trigger_rules jsonb NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  voice_enabled boolean NOT NULL,
  voice_id text,
  voice_response_mode text NOT NULL,
  funnel_actions jsonb NOT NULL,
  outreach jsonb NOT NULL,
  analysis jsonb NOT NULL
);

CREATE TABLE public.ai_prompt_versions (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  version integer NOT NULL,
  system_prompt text NOT NULL,
  notes text,
  created_by uuid,
  created_at timestamp with time zone NOT NULL
);

CREATE TABLE public.ai_source_profiles (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  source text NOT NULL,
  label text,
  instruction text NOT NULL,
  outreach_instruction text NOT NULL,
  outreach_template_name text,
  funnel_mode text NOT NULL,
  initial_stage_id uuid,
  is_active boolean NOT NULL,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL
);

CREATE TABLE public.api_keys (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  name text NOT NULL,
  key_hash text NOT NULL,
  key_prefix text NOT NULL,
  created_by uuid,
  last_used_at timestamp with time zone,
  revoked_at timestamp with time zone,
  created_at timestamp with time zone NOT NULL,
  scopes text[] NOT NULL,
  rate_limit_per_minute integer NOT NULL
);

CREATE TABLE public.api_keys_registry (
  id uuid NOT NULL,
  user_id uuid NOT NULL,
  service_name text NOT NULL,
  vault_secret_id uuid NOT NULL,
  label text,
  is_active boolean,
  created_at timestamp with time zone,
  updated_at timestamp with time zone,
  org_id uuid
);

CREATE TABLE public.api_rate_limits (
  key_id uuid NOT NULL,
  window_start timestamp with time zone NOT NULL,
  count integer NOT NULL
);

CREATE TABLE public.api_request_logs (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  key_id uuid,
  method text NOT NULL,
  path text NOT NULL,
  status integer NOT NULL,
  duration_ms integer,
  error text,
  created_at timestamp with time zone NOT NULL
);

CREATE TABLE public.appointments (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  contact_id uuid,
  deal_id uuid,
  owner_id uuid,
  conversation_id uuid,
  title text NOT NULL,
  description text,
  starts_at timestamp with time zone NOT NULL,
  ends_at timestamp with time zone NOT NULL,
  timezone text NOT NULL,
  location text,
  meeting_url text,
  status text NOT NULL,
  source text NOT NULL,
  external_event_id text,
  calendar_sync_status text NOT NULL,
  calendar_sync_error text,
  reminder_sent_at timestamp with time zone,
  confirmed_at timestamp with time zone,
  no_show_marked_at timestamp with time zone,
  cancel_reason text,
  activity_id uuid,
  metadata jsonb NOT NULL,
  created_by uuid,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL
);

CREATE TABLE public.assistente_conversas (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  user_id uuid NOT NULL,
  titulo text NOT NULL,
  mensagens jsonb NOT NULL,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL
);

CREATE TABLE public.assistente_uso (
  user_id uuid NOT NULL,
  janela timestamp with time zone NOT NULL,
  usos integer NOT NULL
);

CREATE TABLE public.audit_logs (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  user_id uuid,
  action text NOT NULL,
  entity_type text NOT NULL,
  entity_id uuid,
  meta jsonb NOT NULL,
  ip_address text,
  session_id text,
  created_at timestamp with time zone NOT NULL
);

CREATE TABLE public.automation_logs (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  automation_id uuid NOT NULL,
  status text NOT NULL,
  trigger_data jsonb,
  result jsonb,
  error_msg text,
  ran_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL
);

CREATE TABLE public.automations (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  name text NOT NULL,
  description text,
  is_active boolean NOT NULL,
  trigger jsonb NOT NULL,
  conditions jsonb NOT NULL,
  actions jsonb NOT NULL,
  created_by uuid,
  run_count integer NOT NULL,
  error_count integer NOT NULL,
  last_run_at timestamp with time zone,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  from_template_id uuid,
  is_demo boolean NOT NULL
);

CREATE TABLE public.calendar_integrations (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  user_id uuid NOT NULL,
  provider text NOT NULL,
  grant_id text NOT NULL,
  grant_provider text,
  account_email text,
  calendar_id text NOT NULL,
  status text NOT NULL,
  sync_enabled boolean NOT NULL,
  create_meet boolean NOT NULL,
  api_base text,
  last_synced_at timestamp with time zone,
  last_error text,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL
);

CREATE TABLE public.calendar_oauth_states (
  state text NOT NULL,
  org_id uuid NOT NULL,
  user_id uuid NOT NULL,
  app_origin text,
  api_base text,
  created_at timestamp with time zone NOT NULL
);

CREATE TABLE public.calls (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  contact_id uuid,
  deal_id uuid,
  phone_number_id uuid,
  campaign_id uuid,
  direction text NOT NULL,
  status text NOT NULL,
  from_number text,
  to_number text,
  provider_call_sid text,
  elevenlabs_conversation_id text,
  purpose text NOT NULL,
  started_at timestamp with time zone,
  ended_at timestamp with time zone,
  duration_seconds integer,
  recording_path text,
  transcript jsonb NOT NULL,
  summary text,
  classification jsonb,
  activity_id uuid,
  metadata jsonb NOT NULL,
  created_by uuid,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL
);

CREATE TABLE public.campaign_recipients (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  campaign_id uuid NOT NULL,
  contact_id uuid,
  phone_number text NOT NULL,
  status text NOT NULL,
  sent_at timestamp with time zone,
  error_msg text,
  channel_contact_id text,
  is_demo boolean NOT NULL
);

CREATE TABLE public.campaigns (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  name text NOT NULL,
  status text NOT NULL,
  message_template text NOT NULL,
  variables jsonb NOT NULL,
  audience_type text NOT NULL,
  audience_config jsonb NOT NULL,
  source_tag_id uuid,
  scheduled_at timestamp with time zone,
  started_at timestamp with time zone,
  completed_at timestamp with time zone,
  total_recipients integer NOT NULL,
  sent_count integer NOT NULL,
  created_by uuid,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  provider text NOT NULL,
  template_name text,
  template_language text,
  channel text NOT NULL,
  is_demo boolean NOT NULL
);

CREATE TABLE public.capture_forms (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  name text NOT NULL,
  slug text NOT NULL,
  fields jsonb NOT NULL,
  target_pipeline_id uuid,
  target_stage_id uuid,
  automation_id uuid,
  is_active boolean NOT NULL,
  created_at timestamp with time zone NOT NULL,
  source_default text NOT NULL,
  success_message text,
  redirect_url text,
  consent_text text,
  theme jsonb NOT NULL,
  submissions_count integer NOT NULL,
  last_submission_at timestamp with time zone,
  is_demo boolean NOT NULL
);

CREATE TABLE public.channel_accounts (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  provider public.messaging_provider NOT NULL,
  channel text NOT NULL,
  evolution_config_id uuid,
  meta_config_id uuid,
  zernio_account_id text,
  label text NOT NULL,
  role text NOT NULL,
  ai_enabled boolean NOT NULL,
  ai_instruction text NOT NULL,
  ai_funnel_mode text NOT NULL,
  notifications_default boolean NOT NULL,
  is_active boolean NOT NULL,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  provider_status text NOT NULL,
  provider_status_detail text,
  provider_checked_at timestamp with time zone,
  is_demo boolean NOT NULL
);

CREATE TABLE public.channel_distribution_configs (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  channel text NOT NULL,
  distribution_mode public.distribution_mode NOT NULL,
  offline_timeout_minutes integer NOT NULL,
  max_conversations_per_agent integer,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL
);

CREATE TABLE public.companies (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  name text NOT NULL,
  domain text,
  industry text,
  size text,
  website text,
  owner_id uuid,
  custom_fields jsonb NOT NULL,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL,
  import_id uuid
);

CREATE TABLE public.contact_group_members (
  group_id uuid NOT NULL,
  contact_id uuid NOT NULL
);

CREATE TABLE public.contact_groups (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  name text NOT NULL,
  type text NOT NULL,
  criteria jsonb NOT NULL,
  created_by uuid,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL
);

CREATE TABLE public.contact_merges (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  primary_contact_id uuid NOT NULL,
  merged_contact_id uuid NOT NULL,
  merged_by uuid,
  merged_at timestamp with time zone
);

CREATE TABLE public.contact_tags (
  contact_id uuid NOT NULL,
  tag_id uuid NOT NULL
);

CREATE TABLE public.contacts (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  first_name text NOT NULL,
  last_name text,
  email text,
  phone text,
  whatsapp_phone text,
  title text,
  status public.contact_status NOT NULL,
  lead_score integer NOT NULL,
  owner_id uuid,
  company_id uuid,
  source text,
  custom_fields jsonb NOT NULL,
  merged_into_id uuid,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL,
  is_active boolean,
  avatar_url text,
  avatar_synced_at timestamp with time zone,
  client_memory jsonb NOT NULL,
  import_id uuid
);

CREATE TABLE public.conversation_imports (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  source_platform text NOT NULL,
  file_name text,
  total_conversations integer,
  total_messages integer,
  status text NOT NULL,
  error_msg text,
  imported_by uuid,
  started_at timestamp with time zone,
  completed_at timestamp with time zone
);

CREATE TABLE public.conversation_messages (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  conversation_id uuid NOT NULL,
  provider_message_id text,
  direction text NOT NULL,
  type text NOT NULL,
  content text,
  media_url text,
  is_from_ai boolean NOT NULL,
  is_internal_note boolean NOT NULL,
  sent_by uuid,
  status text NOT NULL,
  sent_at timestamp with time zone NOT NULL,
  created_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL,
  scheduled_message_id uuid
);

CREATE TABLE public.conversations (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  contact_id uuid,
  deal_id uuid,
  phone_number text NOT NULL,
  status public.conversation_status NOT NULL,
  assigned_to uuid,
  team_id uuid,
  provider public.messaging_provider NOT NULL,
  provider_conversation_id text,
  last_message_at timestamp with time zone,
  last_message_preview text,
  unread_count integer NOT NULL,
  tags jsonb NOT NULL,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  channel text NOT NULL,
  channel_contact_id text,
  channel_contact_name text,
  is_demo boolean NOT NULL,
  first_response_at timestamp with time zone,
  first_response_minutes integer,
  sla_breached boolean,
  resolved_at timestamp with time zone,
  import_id uuid,
  imported_at timestamp with time zone,
  channel_account_id uuid
);

CREATE TABLE public.crm_connections (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  provider text NOT NULL,
  auth_type text NOT NULL,
  label text,
  vault_secret_id uuid,
  account_domain text,
  api_base text,
  status text NOT NULL,
  structure jsonb NOT NULL,
  stage_map jsonb NOT NULL,
  last_sync_at timestamp with time zone,
  last_error text,
  created_by uuid,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL
);

CREATE TABLE public.crm_oauth_states (
  state text NOT NULL,
  org_id uuid NOT NULL,
  provider text NOT NULL,
  user_id uuid,
  app_origin text,
  created_at timestamp with time zone NOT NULL,
  login_base text
);

CREATE TABLE public.cron_dispatchers (
  nome text NOT NULL,
  quando text NOT NULL,
  fn text NOT NULL,
  criado_em timestamp with time zone NOT NULL
);

CREATE TABLE public.custom_field_definitions (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  entity_type text NOT NULL,
  field_key text NOT NULL,
  field_label text NOT NULL,
  field_type text NOT NULL,
  options jsonb NOT NULL,
  is_required boolean NOT NULL,
  field_order integer NOT NULL,
  created_at timestamp with time zone NOT NULL
);

CREATE TABLE public.deal_products (
  id uuid NOT NULL,
  deal_id uuid NOT NULL,
  product_id uuid NOT NULL,
  quantity numeric NOT NULL,
  unit_price numeric NOT NULL,
  total_price numeric GENERATED ALWAYS AS ((quantity * unit_price)) STORED,
  billing text NOT NULL
);

CREATE TABLE public.deal_tags (
  deal_id uuid NOT NULL,
  tag_id uuid NOT NULL
);

CREATE TABLE public.deals (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  title text NOT NULL,
  value numeric NOT NULL,
  currency text NOT NULL,
  stage_id uuid,
  contact_id uuid,
  company_id uuid,
  owner_id uuid,
  close_date date,
  probability numeric NOT NULL,
  status public.deal_status NOT NULL,
  loss_reason_id uuid,
  qualification jsonb NOT NULL,
  custom_fields jsonb NOT NULL,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL,
  ai_close_probability numeric,
  ai_close_probability_updated_at timestamp with time zone,
  ai_close_factors jsonb,
  import_id uuid,
  closed_at timestamp with time zone
);

CREATE TABLE public.email_connections (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  user_id uuid NOT NULL,
  provider text NOT NULL,
  email text NOT NULL,
  access_token text,
  refresh_token text,
  token_expiry timestamp with time zone,
  is_active boolean NOT NULL,
  created_at timestamp with time zone NOT NULL
);

CREATE TABLE public.email_sequence_enrollments (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  sequence_id uuid NOT NULL,
  contact_id uuid NOT NULL,
  status text NOT NULL,
  current_step integer NOT NULL,
  enrolled_at timestamp with time zone NOT NULL,
  completed_at timestamp with time zone,
  last_sent_at timestamp with time zone
);

CREATE TABLE public.email_sequence_steps (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  sequence_id uuid NOT NULL,
  template_id uuid,
  delay_days integer NOT NULL,
  "order" integer NOT NULL,
  is_demo boolean NOT NULL
);

CREATE TABLE public.email_sequences (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  name text NOT NULL,
  is_active boolean NOT NULL,
  created_at timestamp with time zone NOT NULL,
  from_template_id uuid,
  is_demo boolean NOT NULL
);

CREATE TABLE public.email_settings (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  provider text NOT NULL,
  from_name text,
  from_email text,
  reply_to text,
  domain_verified boolean NOT NULL,
  api_base text,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL
);

CREATE TABLE public.email_templates (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  name text NOT NULL,
  subject text NOT NULL,
  body_html text NOT NULL,
  variables jsonb NOT NULL,
  created_by uuid,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  from_template_id uuid,
  is_demo boolean NOT NULL
);

CREATE TABLE public.emails (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  user_id uuid,
  contact_id uuid,
  deal_id uuid,
  direction text NOT NULL,
  subject text,
  body_html text,
  from_email text,
  to_emails jsonb NOT NULL,
  status text NOT NULL,
  thread_id text,
  open_count integer NOT NULL,
  sent_at timestamp with time zone,
  created_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL,
  provider text NOT NULL
);

CREATE TABLE public.erp_integration_configs (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  outbound_url text,
  outbound_auth_type text,
  outbound_auth_config jsonb,
  outbound_events text[],
  outbound_field_mappings jsonb,
  inbound_token text NOT NULL,
  inbound_event_handlers jsonb,
  is_active boolean,
  last_outbound_at timestamp with time zone,
  last_inbound_at timestamp with time zone,
  created_at timestamp with time zone,
  updated_at timestamp with time zone
);

CREATE TABLE public.erp_webhook_logs (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  direction text NOT NULL,
  event_type text NOT NULL,
  payload jsonb,
  status text NOT NULL,
  error_msg text,
  created_at timestamp with time zone
);

CREATE TABLE public.evolution_configs (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  instance_name text NOT NULL,
  display_name text NOT NULL,
  server_url text NOT NULL,
  api_key text NOT NULL,
  status text NOT NULL,
  phone_number text,
  qr_code text,
  is_active boolean NOT NULL,
  connected_at timestamp with time zone,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  webhook_token text NOT NULL
);

CREATE TABLE public.followup_configs (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  is_active boolean NOT NULL,
  max_attempts integer NOT NULL,
  on_limit_reached text NOT NULL,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  from_template_id uuid,
  is_demo boolean NOT NULL
);

CREATE TABLE public.followup_executions (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  conversation_id uuid NOT NULL,
  step_order integer NOT NULL,
  attempts integer NOT NULL,
  status text NOT NULL,
  next_attempt_at timestamp with time zone,
  cancelled_at timestamp with time zone,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL
);

CREATE TABLE public.followup_steps (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  "order" integer NOT NULL,
  delay_hours integer NOT NULL,
  message_template text NOT NULL,
  created_at timestamp with time zone NOT NULL,
  media_path text,
  media_url text,
  media_type text,
  media_filename text,
  is_demo boolean NOT NULL
);

CREATE TABLE public.google_oauth_tokens (
  id uuid NOT NULL,
  user_id uuid NOT NULL,
  access_token text NOT NULL,
  refresh_token text,
  token_expiry timestamp with time zone,
  scopes text[],
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL
);

CREATE TABLE public.import_rows (
  id uuid NOT NULL,
  import_id uuid NOT NULL,
  org_id uuid NOT NULL,
  row_number integer NOT NULL,
  raw jsonb NOT NULL,
  status text NOT NULL,
  entity_type text,
  entity_id uuid,
  error text,
  created_at timestamp with time zone NOT NULL
);

CREATE TABLE public.imports (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  kind text NOT NULL,
  source text NOT NULL,
  file_name text,
  status text NOT NULL,
  mapping jsonb NOT NULL,
  stats jsonb NOT NULL,
  error_report text,
  created_by uuid,
  created_at timestamp with time zone NOT NULL,
  completed_at timestamp with time zone,
  undone_at timestamp with time zone,
  connection_id uuid
);

CREATE TABLE public.integration_configs (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  provider text NOT NULL,
  config jsonb NOT NULL,
  is_active boolean NOT NULL,
  connected_at timestamp with time zone NOT NULL,
  connected_by uuid
);

CREATE TABLE public.integration_sandbox_captures (
  id uuid NOT NULL,
  session_id uuid NOT NULL,
  org_id uuid NOT NULL,
  method text NOT NULL,
  path text NOT NULL,
  query jsonb NOT NULL,
  headers jsonb NOT NULL,
  body jsonb,
  raw_body text,
  response_status integer NOT NULL,
  created_at timestamp with time zone NOT NULL
);

CREATE TABLE public.integration_sandbox_sessions (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  token text NOT NULL,
  label text,
  response_status integer NOT NULL,
  webhook_url text,
  webhook_events jsonb,
  expires_at timestamp with time zone NOT NULL,
  created_at timestamp with time zone NOT NULL
);

CREATE TABLE public.invites (
  id uuid NOT NULL,
  email text NOT NULL,
  role public.app_role NOT NULL,
  crm_role public.crm_role,
  invited_by uuid,
  created_at timestamp with time zone NOT NULL,
  expires_at timestamp with time zone NOT NULL,
  accepted_at timestamp with time zone,
  revoked_at timestamp with time zone
);

CREATE TABLE public.knowledge_chunks (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  document_id uuid NOT NULL,
  chunk_index integer NOT NULL,
  content text NOT NULL,
  fts tsvector GENERATED ALWAYS AS (to_tsvector('portuguese'::regconfig, content)) STORED,
  created_at timestamp with time zone NOT NULL
);

CREATE TABLE public.knowledge_documents (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  title text NOT NULL,
  content text NOT NULL,
  doc_type text NOT NULL,
  source_url text,
  file_name text,
  fingerprint text,
  status text NOT NULL,
  is_active boolean NOT NULL,
  ingestion_report jsonb NOT NULL,
  error_message text,
  chunk_count integer NOT NULL,
  created_by uuid,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL
);

CREATE TABLE public.knowledge_facts (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  title text NOT NULL,
  category text NOT NULL,
  question text,
  fact text NOT NULL,
  source text,
  status text NOT NULL,
  is_active boolean NOT NULL,
  always_include boolean NOT NULL,
  valid_from timestamp with time zone NOT NULL,
  expires_at timestamp with time zone,
  confirmed_by uuid,
  confirmed_at timestamp with time zone,
  fts tsvector GENERATED ALWAYS AS (to_tsvector('portuguese'::regconfig, ((((COALESCE(title, ''::text) || ' '::text) || COALESCE(question, ''::text)) || ' '::text) || fact))) STORED,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL
);

CREATE TABLE public.lead_score_history (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  contact_id uuid NOT NULL,
  points integer NOT NULL,
  reason text NOT NULL,
  created_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL,
  channel text
);

CREATE TABLE public.lead_scoring_rules (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  event_type text NOT NULL,
  label text NOT NULL,
  points integer NOT NULL,
  is_active boolean NOT NULL,
  created_at timestamp with time zone NOT NULL,
  channel text,
  is_demo boolean NOT NULL
);

CREATE TABLE public.library_templates (
  id uuid NOT NULL,
  category text NOT NULL,
  subcategory text NOT NULL,
  title text NOT NULL,
  description text NOT NULL,
  preview text,
  content jsonb NOT NULL,
  tags text[],
  is_active boolean,
  sort_order integer,
  created_at timestamp with time zone
);

CREATE TABLE public.loss_reasons (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  label text NOT NULL,
  "order" integer NOT NULL
);

CREATE TABLE public.meeting_playbooks (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  name text NOT NULL,
  meeting_type text NOT NULL,
  playbook_content text NOT NULL,
  checklist jsonb NOT NULL,
  is_default boolean NOT NULL,
  created_by uuid,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL
);

CREATE TABLE public.meeting_rooms (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  appointment_id uuid,
  deal_id uuid,
  contact_id uuid,
  host_user_id uuid NOT NULL,
  title text NOT NULL,
  livekit_room_name text NOT NULL,
  status text NOT NULL,
  guest_token_hash text,
  guest_token_expires_at timestamp with time zone,
  recording_enabled boolean NOT NULL,
  recording_path text,
  started_at timestamp with time zone,
  ended_at timestamp with time zone,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  recording_egress_id text,
  recording_started_at timestamp with time zone,
  transcribing boolean NOT NULL,
  briefing_md text,
  ata jsonb,
  wrapup_at timestamp with time zone,
  wrapup_activity_id uuid,
  recording_error text,
  transcribing_at timestamp with time zone,
  playbook_id uuid,
  coach jsonb,
  is_demo boolean NOT NULL
);

CREATE TABLE public.meeting_transcripts (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  meeting_room_id uuid NOT NULL,
  participant_identity text,
  participant_name text NOT NULL,
  text text NOT NULL,
  ts timestamp with time zone NOT NULL,
  is_final boolean NOT NULL,
  created_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL
);

CREATE TABLE public.messaging_config (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  provider public.messaging_provider NOT NULL,
  distribution_mode public.distribution_mode NOT NULL,
  offline_timeout_minutes integer NOT NULL,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL
);

CREATE TABLE public.meta_configs (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  display_name text NOT NULL,
  phone_number_id text NOT NULL,
  business_account_id text NOT NULL,
  access_token text NOT NULL,
  phone_number text,
  status text NOT NULL,
  is_active boolean NOT NULL,
  settings jsonb NOT NULL,
  webhook_verified boolean NOT NULL,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  app_secret text,
  webhook_verify_token text NOT NULL
);

CREATE TABLE public.notification_deliveries (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  notification_id uuid NOT NULL,
  user_id uuid NOT NULL,
  channel text NOT NULL,
  status text NOT NULL,
  attempts integer NOT NULL,
  last_error text,
  scheduled_at timestamp with time zone NOT NULL,
  sent_at timestamp with time zone,
  created_at timestamp with time zone NOT NULL
);

CREATE TABLE public.notification_preferences (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  user_id uuid NOT NULL,
  event_type text NOT NULL,
  channel_in_app boolean NOT NULL,
  channel_whatsapp boolean NOT NULL,
  channel_email boolean NOT NULL
);

CREATE TABLE public.notification_templates (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  event_type text NOT NULL,
  title_template text NOT NULL,
  body_template text NOT NULL,
  email_subject text NOT NULL,
  email_html text NOT NULL,
  whatsapp_text text NOT NULL,
  whatsapp_template_name text,
  updated_at timestamp with time zone NOT NULL
);

CREATE TABLE public.notifications (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  user_id uuid NOT NULL,
  type text NOT NULL,
  title text NOT NULL,
  body text,
  entity_type text,
  entity_id uuid,
  is_read boolean NOT NULL,
  created_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL
);

CREATE TABLE public.nps_configs (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  is_active boolean,
  message text NOT NULL,
  thank_you_message text NOT NULL,
  delay_minutes integer NOT NULL,
  active_channels text[],
  created_at timestamp with time zone,
  updated_at timestamp with time zone,
  is_demo boolean NOT NULL
);

CREATE TABLE public.nps_responses (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  conversation_id uuid NOT NULL,
  contact_id uuid,
  agent_id uuid,
  score integer,
  comment text,
  channel text,
  responded_at timestamp with time zone,
  sent_at timestamp with time zone,
  thanked_at timestamp with time zone,
  is_demo boolean NOT NULL
);

CREATE TABLE public.onboarding_progress (
  id uuid NOT NULL,
  user_id uuid NOT NULL,
  completed_steps jsonb,
  is_completed boolean,
  created_at timestamp with time zone,
  updated_at timestamp with time zone
);

CREATE TABLE public.organizations (
  id uuid NOT NULL,
  name text NOT NULL,
  logo_url text,
  timezone text NOT NULL,
  currency text NOT NULL,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  business_sector text,
  business_description text,
  target_audience text,
  main_problem_solved text,
  brand_tone text,
  ai_prohibitions text,
  good_response_example text,
  setup_completed boolean,
  setup_completed_at timestamp with time zone,
  company_size text,
  auto_create_deal_on_conversation boolean NOT NULL,
  history_settings jsonb NOT NULL,
  business_model text NOT NULL,
  sells text NOT NULL,
  starter_kit_applied_at timestamp with time zone,
  distribuicao_leads text NOT NULL,
  modulos jsonb NOT NULL,
  proposta_condicoes text,
  proposta_validade_dias integer NOT NULL,
  proposta_rodape text
);

CREATE TABLE public.phone_numbers (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  e164 text NOT NULL,
  label text,
  provider text NOT NULL,
  twilio_sid text,
  elevenlabs_phone_number_id text,
  inbound_behavior text NOT NULL,
  forward_to text,
  outbound_enabled boolean NOT NULL,
  status text NOT NULL,
  capabilities jsonb NOT NULL,
  metadata jsonb NOT NULL,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL
);

CREATE TABLE public.pipeline_stages (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  pipeline_id uuid NOT NULL,
  name text NOT NULL,
  "order" integer NOT NULL,
  color text NOT NULL,
  win_probability numeric NOT NULL,
  created_at timestamp with time zone NOT NULL,
  auto_message_template text,
  auto_message_delay_hours integer,
  required_fields jsonb,
  move_on_reply boolean NOT NULL,
  move_on_reply_from_stage_id uuid,
  ai_trigger_criteria text,
  gerar_proposta_ao_entrar boolean NOT NULL
);

CREATE TABLE public.pipelines (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  name text NOT NULL,
  currency text NOT NULL,
  is_default boolean NOT NULL,
  created_at timestamp with time zone NOT NULL
);

CREATE TABLE public.products (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  name text NOT NULL,
  description text,
  price numeric NOT NULL,
  currency text NOT NULL,
  is_active boolean NOT NULL,
  custom_fields jsonb NOT NULL,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL,
  stock_quantity integer,
  stock_minimum_alert integer,
  track_stock boolean,
  kind text NOT NULL,
  billing text NOT NULL,
  unit text,
  duration_minutes integer,
  setup_fee numeric NOT NULL
);

CREATE TABLE public.profiles (
  id uuid NOT NULL,
  full_name text NOT NULL,
  email text NOT NULL,
  avatar_url text,
  status text,
  is_active boolean NOT NULL,
  is_approved boolean NOT NULL,
  created_at timestamp with time zone,
  updated_at timestamp with time zone,
  phone text,
  company text,
  org_id uuid,
  crm_role public.crm_role,
  manager_id uuid,
  assigned_channels text[] NOT NULL
);

CREATE TABLE public.project_config (
  key text NOT NULL,
  value text NOT NULL,
  updated_at timestamp with time zone
);

CREATE TABLE public.quick_replies (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  shortcut text NOT NULL,
  title text NOT NULL,
  message text NOT NULL,
  category text,
  is_active boolean,
  created_by uuid,
  created_at timestamp with time zone,
  updated_at timestamp with time zone,
  is_demo boolean NOT NULL
);

CREATE TABLE public.sales_goals (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  goal_type text NOT NULL,
  target_value numeric NOT NULL,
  current_value numeric NOT NULL,
  period_month integer NOT NULL,
  period_year integer NOT NULL,
  assign_type text NOT NULL,
  user_id uuid,
  team_id uuid,
  created_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL,
  goal_subtype text,
  criteria jsonb,
  name text,
  period_kind text NOT NULL,
  period_start date NOT NULL,
  period_end date NOT NULL,
  filters jsonb NOT NULL
);

CREATE TABLE public.scheduled_messages (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  contact_id uuid NOT NULL,
  conversation_id uuid,
  deal_id uuid,
  message text NOT NULL,
  channel text,
  scheduled_at timestamp with time zone NOT NULL,
  status text NOT NULL,
  sent_at timestamp with time zone,
  error_msg text,
  created_by uuid,
  pipeline_stage_id uuid,
  created_at timestamp with time zone
);

CREATE TABLE public.scheduling_policies (
  org_id uuid NOT NULL,
  ai_enabled boolean NOT NULL,
  default_duration_minutes integer NOT NULL,
  buffer_minutes integer NOT NULL,
  min_notice_minutes integer NOT NULL,
  max_days_ahead integer NOT NULL,
  weekdays integer[] NOT NULL,
  start_time time without time zone NOT NULL,
  end_time time without time zone NOT NULL,
  require_literal_confirmation boolean NOT NULL,
  default_owner_id uuid,
  reminder_minutes_before integer NOT NULL,
  reminder_text text NOT NULL,
  reminder_template_name text,
  no_show_after_minutes integer NOT NULL,
  no_show_text text NOT NULL,
  updated_at timestamp with time zone NOT NULL
);

CREATE TABLE public.setup_progress (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  completed_steps text[],
  current_step text,
  created_at timestamp with time zone,
  updated_at timestamp with time zone
);

CREATE TABLE public.sla_configs (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  first_response_minutes integer NOT NULL,
  resolution_hours integer NOT NULL,
  alert_threshold_percent integer NOT NULL,
  active_channels text[],
  is_active boolean,
  created_at timestamp with time zone,
  updated_at timestamp with time zone
);

CREATE TABLE public.subido_feed_settings (
  org_id uuid NOT NULL,
  api_key_hash text,
  api_key_last4 text,
  updated_at timestamp with time zone NOT NULL,
  updated_by uuid
);

CREATE TABLE public.tags (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  name text NOT NULL,
  color text NOT NULL,
  is_demo boolean NOT NULL
);

CREATE TABLE public.team_members (
  team_id uuid NOT NULL,
  user_id uuid NOT NULL
);

CREATE TABLE public.teams (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  name text NOT NULL,
  manager_id uuid,
  created_at timestamp with time zone NOT NULL
);

CREATE TABLE public.tracking_events (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  contact_id uuid,
  visitor_id text,
  event_type text NOT NULL,
  page_url text,
  meta jsonb NOT NULL,
  created_at timestamp with time zone NOT NULL
);

CREATE TABLE public.unanswered_questions (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  conversation_id uuid,
  contact_id uuid,
  question text NOT NULL,
  context text,
  status text NOT NULL,
  kind text NOT NULL,
  metadata jsonb NOT NULL,
  resolved_fact_id uuid,
  created_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL
);

CREATE TABLE public.user_roles (
  id uuid NOT NULL,
  user_id uuid NOT NULL,
  role public.app_role NOT NULL,
  created_at timestamp with time zone
);

CREATE TABLE public.voice_agents (
  org_id uuid NOT NULL,
  elevenlabs_agent_id text,
  voice_id text,
  first_message text NOT NULL,
  language text NOT NULL,
  max_duration_seconds integer NOT NULL,
  prompt_extra text,
  webhook_secret text NOT NULL,
  api_base text,
  synced_at timestamp with time zone,
  last_error text,
  updated_at timestamp with time zone NOT NULL
);

CREATE TABLE public.voice_campaign_contacts (
  id uuid NOT NULL,
  campaign_id uuid NOT NULL,
  org_id uuid NOT NULL,
  contact_id uuid NOT NULL,
  status text NOT NULL,
  call_id uuid,
  attempts integer NOT NULL,
  dispatch_after timestamp with time zone NOT NULL,
  last_error text
);

CREATE TABLE public.voice_campaigns (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  name text NOT NULL,
  phone_number_id uuid,
  purpose text NOT NULL,
  instruction text,
  status text NOT NULL,
  max_concurrent integer NOT NULL,
  total integer NOT NULL,
  placed integer NOT NULL,
  completed integer NOT NULL,
  failed integer NOT NULL,
  created_by uuid,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL
);

CREATE TABLE public.webhook_deliveries (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  endpoint_id uuid NOT NULL,
  event_id uuid NOT NULL,
  event text NOT NULL,
  payload jsonb NOT NULL,
  status text NOT NULL,
  attempts integer NOT NULL,
  next_attempt_at timestamp with time zone NOT NULL,
  last_status_code integer,
  last_response text,
  last_error text,
  delivered_at timestamp with time zone,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL
);

CREATE TABLE public.webhook_endpoints (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  name text NOT NULL,
  url text NOT NULL,
  events text[] NOT NULL,
  secret text NOT NULL,
  headers jsonb NOT NULL,
  is_active boolean NOT NULL,
  last_success_at timestamp with time zone,
  last_failure_at timestamp with time zone,
  consecutive_failures integer NOT NULL,
  created_by uuid,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  format text NOT NULL
);

CREATE TABLE public.webhook_inbound_keys (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  name text NOT NULL,
  key_prefix text NOT NULL,
  key_hash text NOT NULL,
  is_active boolean NOT NULL,
  last_used_at timestamp with time zone,
  created_by uuid,
  created_at timestamp with time zone NOT NULL
);

CREATE TABLE public.webhook_inbound_logs (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  key_id uuid,
  idempotency_key text,
  action text,
  status text NOT NULL,
  http_status integer NOT NULL,
  request jsonb,
  response jsonb,
  error text,
  created_at timestamp with time zone NOT NULL
);

CREATE TABLE public.whatsapp_inbound_queue (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  conversation_id uuid NOT NULL,
  message_id uuid NOT NULL,
  reason text NOT NULL,
  status text NOT NULL,
  process_after timestamp with time zone NOT NULL,
  processed_at timestamp with time zone,
  attempts integer NOT NULL,
  last_error text,
  created_at timestamp with time zone NOT NULL
);

CREATE TABLE public.whatsapp_template_drafts (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  name text NOT NULL,
  category text NOT NULL,
  language text NOT NULL,
  body_text text NOT NULL,
  example_params jsonb NOT NULL,
  status text NOT NULL,
  error text,
  submitted_at timestamp with time zone,
  created_at timestamp with time zone NOT NULL,
  is_demo boolean NOT NULL
);

CREATE TABLE public.zernio_configs (
  id uuid NOT NULL,
  org_id uuid NOT NULL,
  api_key text NOT NULL,
  profile_id text NOT NULL,
  webhook_secret text,
  active_channels text[] NOT NULL,
  status text NOT NULL,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL
);
