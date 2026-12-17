-- 0003: funções (inclusive as de trigger e as SECURITY DEFINER)
SET check_function_bodies = false;

CREATE OR REPLACE FUNCTION public.adjust_product_stock()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  r          record;
  v_delta    integer;
  v_novo     integer;
BEGIN
  IF NEW.status = OLD.status THEN
    RETURN NEW;
  END IF;

  IF NEW.status = 'won' THEN
    v_delta := -1;
  ELSIF OLD.status = 'won' THEN
    v_delta := 1;
  ELSE
    RETURN NEW;
  END IF;

  FOR r IN
    SELECT dp.product_id, COALESCE(dp.quantity, 1) AS quantity,
           p.stock_quantity, p.stock_minimum_alert, p.name
      FROM deal_products dp
      JOIN products p ON p.id = dp.product_id
     WHERE dp.deal_id = NEW.id
       AND p.track_stock
       AND p.stock_quantity IS NOT NULL
  LOOP
    v_novo := GREATEST(0, r.stock_quantity + v_delta * r.quantity);

    UPDATE products
       SET stock_quantity = v_novo,
           updated_at = now()
     WHERE id = r.product_id;

    IF v_delta = -1
       AND r.stock_minimum_alert IS NOT NULL
       AND v_novo < r.stock_minimum_alert
       AND r.stock_quantity >= r.stock_minimum_alert THEN
      PERFORM notify_org_admins(
        NEW.org_id,
        'estoque_baixo',
        'Estoque baixo',
        format('%s ficou com %s unidade(s) em estoque (mínimo: %s).', r.name, v_novo, r.stock_minimum_alert),
        'product',
        r.product_id
      );
    END IF;
  END LOOP;

  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.agendar_dispatcher(p_job text, p_schedule text, p_function text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.exigir_chamada_do_servidor();
  PERFORM cron.unschedule(p_job) WHERE EXISTS (SELECT 1 FROM cron.job WHERE jobname = p_job);
  PERFORM cron.schedule(p_job, p_schedule, format('SELECT public.chamar_function(%L)', p_function));
END;
$function$;

CREATE OR REPLACE FUNCTION public.apagar_segredo_conexao_crm()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
BEGIN
  IF OLD.vault_secret_id IS NOT NULL THEN DELETE FROM vault.secrets WHERE id = OLD.vault_secret_id; END IF;
  RETURN OLD;
END;
$function$;

CREATE OR REPLACE FUNCTION public.apagar_segredos_de_canal()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
BEGIN
  IF TG_TABLE_NAME = 'evolution_configs' THEN DELETE FROM vault.secrets WHERE name = 'evolution_api_key:' || OLD.id;
  ELSIF TG_TABLE_NAME = 'meta_configs' THEN DELETE FROM vault.secrets WHERE name IN ('meta_access_token:' || OLD.id, 'meta_app_secret:' || OLD.id);
  ELSIF TG_TABLE_NAME = 'zernio_configs' THEN DELETE FROM vault.secrets WHERE name IN ('zernio_api_key:' || OLD.id, 'zernio_webhook_secret:' || OLD.id);
  END IF;
  RETURN OLD;
END; $function$;

CREATE OR REPLACE FUNCTION public.apagar_tokens_do_gmail()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
BEGIN
  DELETE FROM vault.secrets WHERE name IN ('gmail_access_token:' || OLD.id, 'gmail_refresh_token:' || OLD.id);
  RETURN OLD;
END;
$function$;

CREATE OR REPLACE FUNCTION public.app_url()
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
BEGIN
  PERFORM public.exigir_chamada_do_servidor();
  RETURN (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'app_url' LIMIT 1);
END;
$function$;

CREATE OR REPLACE FUNCTION public.apply_lead_score(p_org uuid, p_contact uuid, p_event text, p_channel text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_points integer;
BEGIN
  IF p_contact IS NULL THEN RETURN 0; END IF;
  IF NOT public.chamada_do_servidor() AND NOT (
    public.user_belongs_to_org(p_org) AND (NOT public.carteira_restrita() OR public.ve_contato(p_contact))
  ) THEN
    RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501';
  END IF;
  v_points := public.pick_lead_scoring_rule(p_org, p_event, p_channel);
  IF v_points IS NULL OR v_points = 0 THEN RETURN 0; END IF;
  INSERT INTO public.lead_score_history (org_id, contact_id, points, reason, channel)
  VALUES (p_org, p_contact, v_points, COALESCE(p_reason, p_event), p_channel);
  UPDATE public.contacts SET lead_score = COALESCE(lead_score, 0) + v_points, updated_at = now()
  WHERE id = p_contact AND org_id = p_org;
  RETURN v_points;
END;
$function$;

CREATE OR REPLACE FUNCTION public.assign_default_org()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _org_id UUID;
BEGIN
  IF NEW.org_id IS NOT NULL THEN RETURN NEW; END IF;
  LOCK TABLE public.organizations IN SHARE ROW EXCLUSIVE MODE;
  SELECT id INTO _org_id FROM public.organizations ORDER BY created_at LIMIT 1;
  IF _org_id IS NULL THEN
    INSERT INTO public.organizations DEFAULT VALUES RETURNING id INTO _org_id;
  END IF;
  UPDATE public.profiles SET org_id = _org_id WHERE id = NEW.id;
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.buscar_conhecimento(p_org uuid, p_consulta text, p_limite integer DEFAULT 6)
 RETURNS TABLE(source_type text, source_id uuid, title text, content text, rank real)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_texto TEXT := left(coalesce(p_consulta, ''), 300);
  v_and TSQUERY;
  v_or TSQUERY;
BEGIN
  PERFORM public.exigir_servidor_ou_mesma_org(p_org);
  v_and := websearch_to_tsquery('portuguese', v_texto);
  SELECT to_tsquery('portuguese', string_agg(w, ' | ')) INTO v_or
    FROM regexp_split_to_table(regexp_replace(v_texto, '[^[:alnum:][:space:]]', ' ', 'g'), '\s+') AS w
   WHERE length(w) > 2;
  IF v_or IS NULL THEN v_or := v_and; END IF;
  RETURN QUERY
  WITH fatos AS (
    SELECT 'fact'::TEXT, f.id, f.title, f.fact,
           (coalesce(ts_rank(f.fts, v_and), 0) * 3.0 + coalesce(ts_rank(f.fts, v_or), 0) * 1.5
            + word_similarity(v_texto, coalesce(f.title, '') || ' ' || coalesce(f.question, '') || ' ' || f.fact) * 1.5)::REAL
    FROM public.knowledge_facts f
    WHERE f.org_id = p_org AND f.status = 'confirmed' AND f.is_active AND NOT f.is_demo
      AND f.valid_from <= now() AND (f.expires_at IS NULL OR f.expires_at > now())
      AND (f.fts @@ v_or OR word_similarity(v_texto, coalesce(f.title, '') || ' ' || coalesce(f.question, '') || ' ' || f.fact) > 0.3)
  ),
  chunks AS (
    SELECT 'chunk'::TEXT, c.id, d.title, c.content,
           (coalesce(ts_rank(c.fts, v_and), 0) * 2.0 + coalesce(ts_rank(c.fts, v_or), 0) + word_similarity(v_texto, c.content))::REAL
    FROM public.knowledge_chunks c
    JOIN public.knowledge_documents d ON d.id = c.document_id AND d.status = 'approved' AND d.is_active
    WHERE c.org_id = p_org AND (c.fts @@ v_or OR word_similarity(v_texto, c.content) > 0.3)
  ),
  faqs AS (
    SELECT 'faq'::TEXT, f.id, f.question, f.answer,
           (coalesce(ts_rank(f.fts, v_and), 0) * 2.5 + coalesce(ts_rank(f.fts, v_or), 0) * 1.2 + word_similarity(v_texto, f.question || ' ' || f.answer) * 1.2)::REAL
    FROM public.ai_knowledge_faqs f
    WHERE f.org_id = p_org AND NOT f.is_demo AND (f.fts @@ v_or OR word_similarity(v_texto, f.question || ' ' || f.answer) > 0.3)
  ),
  objecoes AS (
    SELECT 'objection'::TEXT, o.id, o.objection, o.response,
           (coalesce(ts_rank(o.fts, v_and), 0) * 2.5 + coalesce(ts_rank(o.fts, v_or), 0) * 1.2 + word_similarity(v_texto, o.objection || ' ' || o.response) * 1.2)::REAL
    FROM public.ai_knowledge_objections o
    WHERE o.org_id = p_org AND NOT o.is_demo AND (o.fts @@ v_or OR word_similarity(v_texto, o.objection || ' ' || o.response) > 0.3)
  )
  SELECT * FROM (
    SELECT * FROM fatos UNION ALL SELECT * FROM chunks UNION ALL SELECT * FROM faqs UNION ALL SELECT * FROM objecoes
  ) hits(source_type, source_id, title, content, rank)
  ORDER BY hits.rank DESC
  LIMIT least(greatest(coalesce(p_limite, 6), 1), 50);
END;
$function$;

CREATE OR REPLACE FUNCTION public.capture_nps_response()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_pending record;
  v_match text[];
  v_score integer;
  v_comment text;
BEGIN
  IF NEW.direction <> 'inbound' OR COALESCE(NEW.is_internal_note, false) OR NEW.content IS NULL THEN
    RETURN NEW;
  END IF;

  SELECT id INTO v_pending
    FROM nps_responses
   WHERE conversation_id = NEW.conversation_id
     AND score IS NULL
   ORDER BY sent_at DESC
   LIMIT 1;
  IF v_pending.id IS NULL THEN
    RETURN NEW;
  END IF;

  v_match := regexp_match(NEW.content, '(?:^|[^0-9])(10|[0-9])(?:[^0-9]|$)');
  IF v_match IS NULL THEN
    RETURN NEW;
  END IF;
  v_score := v_match[1]::integer;

  v_comment := btrim(regexp_replace(NEW.content, '(?:^|[^0-9])(10|[0-9])(?:[^0-9]|$)', ' '));
  IF length(v_comment) < 3 THEN
    v_comment := NULL;
  END IF;

  UPDATE nps_responses
     SET score = v_score,
         comment = v_comment,
         responded_at = now()
   WHERE id = v_pending.id;

  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.carteira_restrita()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ SELECT auth.uid() IS NOT NULL AND NOT public.has_role(auth.uid(), 'admin'::app_role) AND NOT EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND crm_role IN ('gerente', 'diretor')); $function$;

CREATE OR REPLACE FUNCTION public.chamada_do_servidor()
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public'
AS $function$
DECLARE
  v_papel text := COALESCE(
    NULLIF(current_setting('request.jwt.claim.role', true), ''),
    NULLIF(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role'
  );
BEGIN
  IF v_papel = 'service_role' THEN
    RETURN true;
  END IF;
  RETURN v_papel IS NULL AND session_user <> 'authenticator';
END;
$function$;

CREATE OR REPLACE FUNCTION public.chamar_function(p_function text, p_timeout_ms integer DEFAULT 5000)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_base text;
BEGIN
  PERFORM public.exigir_chamada_do_servidor(true);
  v_base := public.url_do_projeto();
  IF v_base IS NULL THEN
    RAISE WARNING 'chamar_function(%): URL do projeto ainda não registrada (faça login no app uma vez)', p_function;
    RETURN NULL;
  END IF;
  RETURN net.http_post(
    url := v_base || '/functions/v1/' || p_function,
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-cron-secret', public.internal_cron_secret()),
    body := '{}'::jsonb,
    timeout_milliseconds := p_timeout_ms
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.channel_accounts_estado_so_servidor()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF (NEW.provider_status IS DISTINCT FROM OLD.provider_status OR NEW.provider_status_detail IS DISTINCT FROM OLD.provider_status_detail OR NEW.provider_checked_at IS DISTINCT FROM OLD.provider_checked_at)
     AND NOT public.chamada_do_servidor() THEN
    RAISE EXCEPTION 'O estado do provedor é gravado pelo servidor.' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.channel_accounts_touch()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$ BEGIN NEW.updated_at := now(); RETURN NEW; END; $function$;

CREATE OR REPLACE FUNCTION public.check_email_domain()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _restrict BOOLEAN; _domains TEXT; _email_domain TEXT;
  _allowed_domain TEXT; _is_allowed BOOLEAN := false; _user_count INTEGER;
BEGIN
  SELECT count(*) INTO _user_count FROM public.profiles;
  IF _user_count = 0 THEN RETURN NEW; END IF;
  SELECT (value = 'true') INTO _restrict FROM public.project_config WHERE key = 'restrict_signup_by_domain';
  IF NOT _restrict THEN RETURN NEW; END IF;
  SELECT value INTO _domains FROM public.project_config WHERE key = 'allowed_email_domains';
  _email_domain := split_part(NEW.email, '@', 2);
  FOR _allowed_domain IN SELECT trim(unnest(string_to_array(_domains, ',')))
  LOOP
    IF _email_domain = _allowed_domain OR _email_domain LIKE '%.' || _allowed_domain THEN
      _is_allowed := true; EXIT;
    END IF;
  END LOOP;
  IF NOT _is_allowed THEN
    RAISE EXCEPTION 'Domínio de email não permitido: %', _email_domain;
  END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.confirmar_campo_memoria(p_contact uuid, p_campo text, p_valor text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE v_novo JSONB; v_valor TEXT := nullif(trim(coalesce(p_valor, '')), '');
BEGIN
  IF p_campo NOT IN ('company', 'role', 'primary_pain', 'desired_outcome', 'urgency', 'budget', 'decision_timeline', 'offering_interest', 'next_best_action') THEN
    RAISE EXCEPTION 'Campo inválido' USING ERRCODE = '22023';
  END IF;
  v_novo := CASE WHEN v_valor IS NULL THEN jsonb_build_object('value', NULL, 'status', 'unknown')
    ELSE jsonb_build_object('value', left(v_valor, 200), 'status', 'confirmed', 'source', 'equipe', 'updated_at', now()) END;
  UPDATE public.contacts
     SET client_memory = jsonb_set(jsonb_set(coalesce(client_memory, '{}'::jsonb), '{lead_state}', coalesce(client_memory->'lead_state', '{}'::jsonb), true), ARRAY['lead_state', p_campo], v_novo, true),
         updated_at = now()
   WHERE id = p_contact RETURNING client_memory INTO v_novo;
  IF v_novo IS NULL THEN RAISE EXCEPTION 'Contato não encontrado' USING ERRCODE = 'P0002'; END IF;
  RETURN v_novo;
END; $function$;

CREATE OR REPLACE FUNCTION public.consumir_cota_api(p_key uuid, p_limite integer)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_janela TIMESTAMPTZ := date_trunc('minute', now()); v_total INTEGER;
BEGIN
  INSERT INTO api_rate_limits (key_id, window_start, count) VALUES (p_key, v_janela, 1)
  ON CONFLICT (key_id, window_start) DO UPDATE SET count = api_rate_limits.count + 1 RETURNING count INTO v_total;
  DELETE FROM api_rate_limits WHERE key_id = p_key AND window_start < v_janela - interval '10 minutes';
  RETURN v_total <= p_limite;
END;
$function$;

CREATE OR REPLACE FUNCTION public.consumir_cota_assistente(p_limite integer DEFAULT 60)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_janela TIMESTAMPTZ := date_trunc('hour', now());
  v_usos INTEGER;
BEGIN
  IF auth.uid() IS NULL THEN RETURN false; END IF;
  INSERT INTO assistente_uso (user_id, janela, usos) VALUES (auth.uid(), v_janela, 1)
  ON CONFLICT (user_id, janela) DO UPDATE SET usos = assistente_uso.usos + 1
  RETURNING usos INTO v_usos;
  DELETE FROM assistente_uso WHERE user_id = auth.uid() AND janela < now() - interval '2 days';
  RETURN v_usos <= least(greatest(coalesce(p_limite, 60), 1), 200);
END; $function$;

CREATE OR REPLACE FUNCTION public.conta_canal_config_mesma_org()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _org uuid;
BEGIN
  IF NEW.evolution_config_id IS NOT NULL THEN
    SELECT org_id INTO _org FROM public.evolution_configs WHERE id = NEW.evolution_config_id;
    IF _org IS NULL OR _org <> NEW.org_id THEN RAISE EXCEPTION 'A instância Evolution não pertence a esta organização' USING ERRCODE = 'check_violation'; END IF;
  END IF;
  IF NEW.meta_config_id IS NOT NULL THEN
    SELECT org_id INTO _org FROM public.meta_configs WHERE id = NEW.meta_config_id;
    IF _org IS NULL OR _org <> NEW.org_id THEN RAISE EXCEPTION 'O número da Meta não pertence a esta organização' USING ERRCODE = 'check_violation'; END IF;
  END IF;
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.contas_de_canal()
 RETURNS TABLE(id uuid, provider public.messaging_provider, channel text, label text, role text, ai_enabled boolean, ai_instruction text, ai_funnel_mode text, notifications_default boolean, is_active boolean, created_at timestamp with time zone, evolution_config_id uuid, meta_config_id uuid, zernio_account_id text, estado text, detalhe text, provider_status text, provider_status_detail text, provider_checked_at timestamp with time zone)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT ca.id, ca.provider, ca.channel, ca.label, ca.role, ca.ai_enabled, ca.ai_instruction, ca.ai_funnel_mode,
    ca.notifications_default, ca.is_active, ca.created_at, ca.evolution_config_id, ca.meta_config_id, ca.zernio_account_id,
    CASE WHEN NOT ca.is_active THEN 'desligada'
      WHEN ca.is_demo THEN 'demonstracao' -- exemplo: não conecta a provedor nenhum
      WHEN ca.provider_status = 'desconectada' THEN 'desconectada'
      WHEN ca.provider = 'evolution' THEN CASE e.status WHEN 'connected' THEN 'conectada' WHEN 'disconnected' THEN 'desconectada' ELSE 'aguardando' END
      WHEN ca.provider = 'meta_official' THEN CASE WHEN m.webhook_verified AND m.is_active THEN 'conectada' ELSE 'aguardando' END
      ELSE CASE WHEN z.status IN ('connected', 'active') THEN 'conectada' ELSE 'aguardando' END END AS estado,
    CASE ca.provider WHEN 'evolution' THEN COALESCE(NULLIF(e.phone_number, ''), e.instance_name)
      WHEN 'meta_official' THEN COALESCE(NULLIF(m.phone_number, ''), m.phone_number_id)
      ELSE COALESCE(ca.zernio_account_id, z.profile_id) END AS detalhe,
    ca.provider_status, ca.provider_status_detail, ca.provider_checked_at
  FROM public.channel_accounts ca
  LEFT JOIN public.evolution_configs e ON e.id = ca.evolution_config_id
  LEFT JOIN public.meta_configs m ON m.id = ca.meta_config_id
  LEFT JOIN public.zernio_configs z ON z.org_id = ca.org_id AND ca.provider = 'zernio'
  WHERE ca.org_id = public.current_org_id()
  ORDER BY ca.created_at DESC;
$function$;

CREATE OR REPLACE FUNCTION public.contato_registra_anuncio(p_org uuid, p_contact uuid, p_campos jsonb, p_origem text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_linhas integer;
BEGIN
  PERFORM public.exigir_chamada_do_servidor();
  UPDATE public.contacts
     SET custom_fields = p_campos || COALESCE(custom_fields, '{}'::jsonb),
         source = CASE
           WHEN COALESCE(source, '') IN ('', 'whatsapp', 'instagram', 'messenger', 'facebook', 'telegram', 'tiktok', 'twitter', 'linkedin', 'sms', 'email', 'voice')
             THEN p_origem ELSE source END,
         updated_at = now()
   WHERE id = p_contact
     AND org_id = p_org
     AND COALESCE(custom_fields->>'utm_campaign', '') = '';
  GET DIAGNOSTICS v_linhas = ROW_COUNT;
  RETURN v_linhas > 0;
END;
$function$;

CREATE OR REPLACE FUNCTION public.conversa_conta_mesma_org()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _org uuid;
BEGIN
  IF NEW.channel_account_id IS NULL THEN RETURN NEW; END IF;
  SELECT org_id INTO _org FROM public.channel_accounts WHERE id = NEW.channel_account_id;
  IF _org IS NULL OR _org <> NEW.org_id THEN
    RAISE EXCEPTION 'A conta de canal não pertence a esta organização' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.create_notification(p_org uuid, p_user uuid, p_event_type text, p_title text, p_body text, p_entity_type text, p_entity_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_pref RECORD;
  v_tpl RECORD;
  v_vars JSONB;
  v_titulo TEXT := p_title;
  v_corpo TEXT := p_body;
  v_id UUID;
  v_tem_pref BOOLEAN := false;
BEGIN
  IF p_user IS NULL OR p_org IS NULL THEN
    RETURN;
  END IF;
  PERFORM public.exigir_servidor_ou_mesma_org(p_org);
  IF NOT EXISTS (SELECT 1 FROM profiles WHERE id = p_user AND org_id = p_org) THEN
    RETURN;
  END IF;
  SELECT channel_in_app, channel_email, channel_whatsapp INTO v_pref
  FROM notification_preferences
  WHERE user_id = p_user AND org_id = p_org AND event_type = p_event_type;
  v_tem_pref := FOUND;
  IF v_tem_pref AND v_pref.channel_in_app = false AND NOT COALESCE(v_pref.channel_email, false) AND NOT COALESCE(v_pref.channel_whatsapp, false) THEN
    RETURN;
  END IF;
  SELECT t.title_template, t.body_template INTO v_tpl
  FROM notification_templates t WHERE t.org_id = p_org AND t.event_type = p_event_type;
  IF FOUND THEN
    v_vars := jsonb_build_object(
      'title', COALESCE(p_title, ''),
      'body', COALESCE(p_body, ''),
      'user.first_name', COALESCE((SELECT split_part(full_name, ' ', 1) FROM profiles WHERE id = p_user), '')
    );
    v_titulo := NULLIF(renderizar_modelo(v_tpl.title_template, v_vars), '');
    v_corpo := NULLIF(renderizar_modelo(v_tpl.body_template, v_vars), '');
  END IF;
  IF NOT v_tem_pref OR v_pref.channel_in_app THEN
    INSERT INTO notifications (org_id, user_id, type, title, body, entity_type, entity_id)
    VALUES (p_org, p_user, p_event_type, COALESCE(v_titulo, p_title), v_corpo, p_entity_type, p_entity_id)
    RETURNING id INTO v_id;
  ELSE
    INSERT INTO notifications (org_id, user_id, type, title, body, entity_type, entity_id, is_read)
    VALUES (p_org, p_user, p_event_type, COALESCE(v_titulo, p_title), v_corpo, p_entity_type, p_entity_id, true)
    RETURNING id INTO v_id;
  END IF;
  IF v_tem_pref AND v_pref.channel_email THEN
    INSERT INTO notification_deliveries (org_id, notification_id, user_id, channel) VALUES (p_org, v_id, p_user, 'email');
  END IF;
  IF v_tem_pref AND v_pref.channel_whatsapp THEN
    INSERT INTO notification_deliveries (org_id, notification_id, user_id, channel) VALUES (p_org, v_id, p_user, 'whatsapp');
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.create_secret(new_secret text, new_name text, new_description text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  sid uuid;
BEGIN
  PERFORM public.exigir_chamada_do_servidor();
  SELECT id INTO sid FROM vault.secrets WHERE name = new_name;
  IF sid IS NOT NULL THEN
    PERFORM vault.update_secret(sid, new_secret, new_name, new_description);
    RETURN sid;
  END IF;
  RETURN vault.create_secret(new_secret, new_name, new_description);
END;
$function$;

CREATE OR REPLACE FUNCTION public.criar_chave_api(p_name text, p_scopes text[], p_rate_limit integer DEFAULT 120)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
DECLARE
  v_org UUID;
  v_chave TEXT;
  v_id UUID;
  v_escopo TEXT;
BEGIN
  IF NOT has_role(auth.uid(), 'admin'::app_role) THEN
    RAISE EXCEPTION 'Apenas administradores' USING ERRCODE = '42501';
  END IF;
  SELECT org_id INTO v_org FROM profiles WHERE id = auth.uid();
  IF v_org IS NULL THEN RAISE EXCEPTION 'Organização não encontrada'; END IF;
  IF coalesce(trim(p_name), '') = '' THEN RAISE EXCEPTION 'Dê um nome para a chave (ex.: a ferramenta que vai usar)'; END IF;
  IF p_scopes IS NULL OR array_length(p_scopes, 1) IS NULL THEN RAISE EXCEPTION 'Escolha ao menos um escopo'; END IF;
  FOREACH v_escopo IN ARRAY p_scopes LOOP
    IF v_escopo NOT IN ('contacts:read','contacts:write','deals:read','deals:write','conversations:read','conversations:write',
                        'pipelines:read','activities:write','products:read','products:write','knowledge:read') THEN
      RAISE EXCEPTION 'Escopo desconhecido: %', v_escopo;
    END IF;
  END LOOP;

  v_chave := 'fcrm_live_' || replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
  INSERT INTO api_keys (org_id, name, key_prefix, key_hash, scopes, rate_limit_per_minute, created_by)
  VALUES (v_org, trim(p_name), left(v_chave, 18), encode(digest(v_chave, 'sha256'), 'hex'), p_scopes,
          GREATEST(10, LEAST(coalesce(p_rate_limit, 120), 3000)), auth.uid())
  RETURNING id INTO v_id;
  RETURN jsonb_build_object('id', v_id, 'key', v_chave);
END;
$function$;

CREATE OR REPLACE FUNCTION public.criar_chave_webhook(p_name text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
DECLARE
  v_org uuid;
  v_chave text;
  v_id uuid;
BEGIN
  IF NOT has_role(auth.uid(), 'admin'::app_role) THEN
    RAISE EXCEPTION 'Apenas administradores' USING ERRCODE = '42501';
  END IF;
  SELECT org_id INTO v_org FROM profiles WHERE id = auth.uid();
  IF v_org IS NULL THEN
    RAISE EXCEPTION 'Organização não encontrada';
  END IF;
  IF coalesce(trim(p_name), '') = '' THEN
    RAISE EXCEPTION 'Dê um nome para a chave (ex.: a solução que vai usar)';
  END IF;
  v_chave := 'fcrm_' || replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
  INSERT INTO webhook_inbound_keys (org_id, name, key_prefix, key_hash, created_by)
  VALUES (v_org, trim(p_name), left(v_chave, 13), encode(digest(v_chave, 'sha256'), 'hex'), auth.uid())
  RETURNING id INTO v_id;
  RETURN jsonb_build_object('id', v_id, 'key', v_chave);
END;
$function$;

CREATE OR REPLACE FUNCTION public.current_org_id()
 RETURNS uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT org_id FROM public.profiles
  WHERE id = auth.uid() AND is_approved AND is_active;
$function$;

CREATE OR REPLACE FUNCTION public.definir_conta_de_notificacoes(p_conta uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_org uuid := public.current_org_id();
BEGIN
  IF v_org IS NULL OR NOT public.org_admin(v_org) THEN
    RAISE EXCEPTION 'Só o administrador escolhe o número que envia os avisos.';
  END IF;
  PERFORM pg_advisory_xact_lock(hashtext('conta_de_notificacoes:' || v_org::text));
  IF p_conta IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.channel_accounts
    WHERE id = p_conta AND org_id = v_org AND is_active AND channel = 'whatsapp'
  ) THEN
    RAISE EXCEPTION 'Conta de WhatsApp não encontrada nesta organização.';
  END IF;
  UPDATE public.channel_accounts SET notifications_default = false
  WHERE org_id = v_org AND notifications_default;
  IF p_conta IS NOT NULL THEN
    UPDATE public.channel_accounts SET notifications_default = true WHERE id = p_conta;
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.definir_dono_do_contato()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ BEGIN IF NEW.owner_id IS NOT NULL THEN RETURN NEW; END IF; IF public.carteira_restrita() THEN NEW.owner_id := auth.uid(); ELSIF auth.uid() IS NULL AND EXISTS (SELECT 1 FROM organizations WHERE id = NEW.org_id AND distribuicao_leads = 'rodizio') THEN NEW.owner_id := public.proximo_vendedor_do_rodizio(NEW.org_id); END IF; RETURN NEW; END; $function$;

CREATE OR REPLACE FUNCTION public.definir_dono_do_negocio()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ BEGIN IF NEW.owner_id IS NOT NULL THEN RETURN NEW; END IF; IF public.carteira_restrita() THEN NEW.owner_id := auth.uid(); ELSIF NEW.contact_id IS NOT NULL THEN SELECT owner_id INTO NEW.owner_id FROM contacts WHERE id = NEW.contact_id; END IF; RETURN NEW; END; $function$;

CREATE OR REPLACE FUNCTION public.delete_secret(p_name text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
DECLARE v_id uuid;
BEGIN
  PERFORM public.exigir_chamada_do_servidor();
  SELECT id INTO v_id FROM vault.secrets WHERE name = p_name;
  IF v_id IS NULL THEN RETURN false; END IF;
  DELETE FROM vault.secrets WHERE id = v_id;
  RETURN true;
END; $function$;

CREATE OR REPLACE FUNCTION public.desfazer_importacao(p_import uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_org UUID; v_status TEXT; v_atividades INTEGER := 0; v_negocios INTEGER := 0; v_contatos INTEGER := 0; v_empresas INTEGER := 0;
BEGIN
  IF NOT has_role(auth.uid(), 'admin'::app_role) THEN RAISE EXCEPTION 'Apenas administradores' USING ERRCODE = '42501'; END IF;
  SELECT org_id, status INTO v_org, v_status FROM imports WHERE id = p_import;
  IF v_org IS NULL OR v_org <> public.current_org_id() THEN RAISE EXCEPTION 'Importação não encontrada'; END IF;
  IF v_status = 'undone' THEN RAISE EXCEPTION 'Esta importação já foi desfeita'; END IF;
  WITH alvo AS (SELECT entity_id FROM import_rows WHERE import_id = p_import AND status = 'created' AND entity_type = 'activity')
  DELETE FROM activities WHERE id IN (SELECT entity_id FROM alvo);
  GET DIAGNOSTICS v_atividades = ROW_COUNT;
  WITH alvo AS (SELECT entity_id FROM import_rows WHERE import_id = p_import AND status = 'created' AND entity_type = 'deal')
  DELETE FROM deals WHERE id IN (SELECT entity_id FROM alvo);
  GET DIAGNOSTICS v_negocios = ROW_COUNT;
  WITH alvo AS (SELECT entity_id FROM import_rows WHERE import_id = p_import AND status = 'created' AND entity_type = 'contact')
  DELETE FROM contacts WHERE id IN (SELECT entity_id FROM alvo);
  GET DIAGNOSTICS v_contatos = ROW_COUNT;
  WITH alvo AS (SELECT entity_id FROM import_rows WHERE import_id = p_import AND status = 'created' AND entity_type = 'company')
  DELETE FROM companies WHERE id IN (SELECT entity_id FROM alvo)
    AND NOT EXISTS (SELECT 1 FROM contacts c WHERE c.company_id = companies.id)
    AND NOT EXISTS (SELECT 1 FROM deals d WHERE d.company_id = companies.id);
  GET DIAGNOSTICS v_empresas = ROW_COUNT;
  UPDATE imports SET status = 'undone', undone_at = now() WHERE id = p_import;
  RETURN jsonb_build_object('activities', v_atividades, 'deals', v_negocios, 'contacts', v_contatos, 'companies', v_empresas);
END;
$function$;

CREATE OR REPLACE FUNCTION public.do_meu_time(p_user uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT p_user IS NOT NULL
     AND (p_user = auth.uid() OR EXISTS (SELECT 1 FROM profiles WHERE id = p_user AND manager_id = auth.uid()));
$function$;

CREATE OR REPLACE FUNCTION public.e_gerente()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT auth.uid() IS NOT NULL
     AND NOT public.has_role(auth.uid(), 'admin'::app_role)
     AND EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND crm_role = 'gerente');
$function$;

CREATE OR REPLACE FUNCTION public.enqueue_automations(p_org uuid, p_trigger_type text, p_trigger_data jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if p_org is null or p_trigger_type is null then return; end if;
  perform public.exigir_servidor_ou_mesma_org(p_org);
  insert into automation_logs (automation_id, org_id, status, trigger_data)
  select a.id, a.org_id, 'queued', coalesce(p_trigger_data, '{}'::jsonb)
  from automations a
  where a.org_id = p_org and a.is_active and a.trigger ->> 'type' = p_trigger_type;
end; $function$;

CREATE OR REPLACE FUNCTION public.enqueue_erp_event(p_org uuid, p_event text, p_payload jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_config record;
BEGIN
  IF p_org IS NULL THEN RETURN; END IF;
  PERFORM public.exigir_servidor_ou_mesma_org(p_org);
  SELECT is_active, outbound_url, outbound_events INTO v_config FROM erp_integration_configs WHERE org_id = p_org;
  IF NOT FOUND OR NOT COALESCE(v_config.is_active, false) OR v_config.outbound_url IS NULL
     OR NOT (p_event = ANY (COALESCE(v_config.outbound_events, '{}'))) THEN RETURN; END IF;
  INSERT INTO erp_webhook_logs (org_id, direction, event_type, payload, status)
  VALUES (p_org, 'outbound', p_event, p_payload, 'pending');
END; $function$;

CREATE OR REPLACE FUNCTION public.enqueue_webhook_event(p_org uuid, p_event text, p_data jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_event_id uuid := gen_random_uuid();
BEGIN
  IF p_org IS NULL THEN
    RETURN;
  END IF;
  IF pg_trigger_depth() = 0 THEN
    PERFORM public.exigir_servidor_ou_mesma_org(p_org);
  END IF;
  INSERT INTO webhook_deliveries (org_id, endpoint_id, event_id, event, payload)
  SELECT e.org_id, e.id, v_event_id, p_event,
         jsonb_build_object(
           'id', v_event_id, 'event', p_event, 'org_id', p_org,
           'occurred_at', to_char(now() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'),
           'source', 'flowcrm', 'data', p_data)
    FROM webhook_endpoints e
   WHERE e.org_id = p_org AND e.is_active AND (p_event = ANY (e.events) OR '*' = ANY (e.events));
END;
$function$;

CREATE OR REPLACE FUNCTION public.ensure_auth_trigger()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _exists boolean;
  _def text;
  _outdated boolean;
BEGIN
  -- Remix não copia dados: a configuração nasce aqui, ligada, para a tela de
  -- Segurança mostrar o mesmo que o gatilho aplica (e o admin poder desligar).
  INSERT INTO public.project_config (key, value, updated_at)
  SELECT 'require_account_approval', 'true', now()
  WHERE NOT EXISTS (SELECT 1 FROM public.project_config WHERE key = 'require_account_approval');

  SELECT EXISTS (
    SELECT 1
    FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'auth'
      AND c.relname = 'users'
      AND t.tgname = 'on_auth_user_created'
      AND NOT t.tgisinternal
  ) INTO _exists;

  -- Considera desatualizada a função que não insere role, não marca admin, ou ainda cita 'agent'.
  BEGIN
    _def := pg_get_functiondef('public.handle_new_user()'::regprocedure);
  EXCEPTION WHEN OTHERS THEN
    _def := '';
  END;
  _outdated := _def = ''
    OR position('public.user_roles' in _def) = 0
    OR position('''admin''::app_role' in _def) = 0
    OR position('''member''::app_role' in _def) = 0
    OR position('''agent''::app_role' in _def) > 0
    -- Versão antiga aprovava sozinha quem se cadastrava sem a configuração gravada.
    OR position('COALESCE(_require_approval, true)' in _def) = 0;

  IF _exists AND NOT _outdated THEN
    RETURN jsonb_build_object('ok', true, 'created', false, 'message', 'Trigger e função já corretos');
  END IF;

  -- Recria a função com a lógica completa e padronizada.
  EXECUTE $ddl$
    CREATE OR REPLACE FUNCTION public.handle_new_user()
    RETURNS TRIGGER
    LANGUAGE plpgsql
    SECURITY DEFINER
    SET search_path = public
    AS $fn$
    DECLARE
      _user_count INTEGER;
      _require_approval BOOLEAN := false;
      _is_first_user BOOLEAN;
    BEGIN
      LOCK TABLE public.profiles IN SHARE ROW EXCLUSIVE MODE;
      SELECT count(*) INTO _user_count FROM public.profiles;
      _is_first_user := (_user_count = 0);
      SELECT (value = 'true') INTO _require_approval
        FROM public.project_config WHERE key = 'require_account_approval';
      _require_approval := COALESCE(_require_approval, true);
      INSERT INTO public.profiles (
        id, email, full_name, avatar_url, status, is_active, is_approved, created_at, updated_at
      ) VALUES (
        NEW.id, NEW.email,
        COALESCE(NEW.raw_user_meta_data->>'full_name', 'Usuário'),
        NEW.raw_user_meta_data->>'avatar_url',
        'offline', true,
        CASE WHEN _is_first_user THEN true WHEN _require_approval THEN false ELSE true END,
        NOW(), NOW()
      )
      ON CONFLICT (id) DO NOTHING;
      INSERT INTO public.user_roles (user_id, role)
      VALUES (NEW.id, CASE WHEN _is_first_user THEN 'admin'::app_role ELSE 'member'::app_role END)
      ON CONFLICT (user_id, role) DO NOTHING;
      RETURN NEW;
    END;
    $fn$;
  $ddl$;

  EXECUTE 'REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated';
  EXECUTE 'DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users';
  EXECUTE 'CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.handle_new_user()';

  RETURN jsonb_build_object('ok', true, 'created', true, 'message', 'Trigger e função recriados');
EXCEPTION WHEN insufficient_privilege THEN
  RETURN jsonb_build_object('ok', false, 'created', false, 'message', 'Insufficient privilege to manage auth.users trigger');
WHEN OTHERS THEN
  RETURN jsonb_build_object('ok', false, 'created', false, 'message', SQLERRM);
END;
$function$;

CREATE OR REPLACE FUNCTION public.erp_on_activity_created()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF (to_jsonb(NEW) ->> 'is_demo') = 'true' THEN RETURN NEW; END IF; -- linha de demonstração não dispara efeito
  PERFORM enqueue_erp_event(NEW.org_id, 'nova_atividade', jsonb_strip_nulls(jsonb_build_object(
    'activity.id', NEW.id,
    'activity.type', NEW.type,
    'activity.title', NEW.title,
    'activity.due_date', NEW.due_date,
    'activity.contact_id', NEW.contact_id,
    'activity.deal_id', NEW.deal_id
  )));
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.erp_on_contact_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_event text;
BEGIN
  IF (to_jsonb(NEW) ->> 'is_demo') = 'true' THEN RETURN NEW; END IF; -- linha de demonstração não dispara efeito
  v_event := CASE WHEN TG_OP = 'INSERT' THEN 'novo_contato' ELSE 'contato_atualizado' END;
  IF TG_OP = 'UPDATE'
     AND NEW.first_name IS NOT DISTINCT FROM OLD.first_name
     AND NEW.last_name IS NOT DISTINCT FROM OLD.last_name
     AND NEW.email IS NOT DISTINCT FROM OLD.email
     AND NEW.phone IS NOT DISTINCT FROM OLD.phone
     AND NEW.whatsapp_phone IS NOT DISTINCT FROM OLD.whatsapp_phone
     AND NEW.company_id IS NOT DISTINCT FROM OLD.company_id
     AND NEW.status IS NOT DISTINCT FROM OLD.status THEN
    RETURN NEW;
  END IF;

  PERFORM enqueue_erp_event(NEW.org_id, v_event, jsonb_strip_nulls(jsonb_build_object(
    'contact.id', NEW.id,
    'contact.name', trim(concat(NEW.first_name, ' ', COALESCE(NEW.last_name, ''))),
    'contact.email', NEW.email,
    'contact.phone', COALESCE(NEW.phone, NEW.whatsapp_phone),
    'contact.status', NEW.status
  )));
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.erp_on_deal_status()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_event text;
  v_payload jsonb;
BEGIN
  IF (to_jsonb(NEW) ->> 'is_demo') = 'true' THEN RETURN NEW; END IF; -- linha de demonstração não dispara efeito
  IF NEW.status = OLD.status THEN
    RETURN NEW;
  END IF;
  IF NEW.status = 'won' THEN
    v_event := 'deal_ganho';
  ELSIF NEW.status = 'lost' THEN
    v_event := 'deal_perdido';
  ELSE
    RETURN NEW;
  END IF;

  SELECT jsonb_strip_nulls(jsonb_build_object(
    'deal.id', d.id,
    'deal.title', d.title,
    'deal.value', d.value,
    'deal.currency', d.currency,
    'deal.close_date', d.close_date,
    'deal.status', d.status,
    'deal.loss_reason', lr.label,
    'contact.name', trim(concat(c.first_name, ' ', COALESCE(c.last_name, ''))),
    'contact.email', c.email,
    'contact.phone', COALESCE(c.phone, c.whatsapp_phone),
    'company.name', co.name,
    'deal.products', (
      SELECT jsonb_agg(jsonb_build_object(
        'name', p.name, 'quantity', dp.quantity, 'total_price', dp.total_price))
      FROM deal_products dp JOIN products p ON p.id = dp.product_id
      WHERE dp.deal_id = d.id
    )
  ))
  INTO v_payload
  FROM deals d
  LEFT JOIN contacts c ON c.id = d.contact_id
  LEFT JOIN companies co ON co.id = d.company_id
  LEFT JOIN loss_reasons lr ON lr.id = d.loss_reason_id
  WHERE d.id = NEW.id;

  PERFORM enqueue_erp_event(NEW.org_id, v_event, v_payload);
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.espelhar_segredos_de_canal()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
BEGIN
  IF TG_TABLE_NAME = 'evolution_configs' THEN
    PERFORM public.vault_gravar_por_nome('evolution_api_key:' || NEW.id, NEW.api_key, 'Evolution: chave global do servidor');
  ELSIF TG_TABLE_NAME = 'meta_configs' THEN
    PERFORM public.vault_gravar_por_nome('meta_access_token:' || NEW.id, NEW.access_token, 'Meta: access token');
    PERFORM public.vault_gravar_por_nome('meta_app_secret:' || NEW.id, NEW.app_secret, 'Meta: app secret');
  ELSIF TG_TABLE_NAME = 'zernio_configs' THEN
    PERFORM public.vault_gravar_por_nome('zernio_api_key:' || NEW.id, NEW.api_key, 'Zernio: API key');
    PERFORM public.vault_gravar_por_nome('zernio_webhook_secret:' || NEW.id, NEW.webhook_secret, 'Zernio: secret do webhook');
  END IF;
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.executar_dispatcher_agora(p_function text)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_req bigint;
BEGIN
  IF NOT has_role(auth.uid(), 'admin'::app_role) THEN RAISE EXCEPTION 'Apenas administradores' USING ERRCODE = '42501'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.cron_dispatchers WHERE fn = p_function) THEN RAISE EXCEPTION 'Dispatcher desconhecido: %', p_function; END IF;
  v_req := public.chamar_function(p_function, 60000);
  IF v_req IS NULL THEN RAISE EXCEPTION 'URL do projeto ainda não registrada'; END IF;
  RETURN v_req;
END; $function$;

CREATE OR REPLACE FUNCTION public.exigir_chamada_do_servidor(p_admin_pode boolean DEFAULT false)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF public.chamada_do_servidor() THEN
    RETURN;
  END IF;
  IF p_admin_pode AND auth.uid() IS NOT NULL AND public.has_role(auth.uid(), 'admin'::public.app_role) THEN
    RETURN;
  END IF;
  RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501';
END;
$function$;

CREATE OR REPLACE FUNCTION public.exigir_servidor_ou_mesma_org(p_org uuid)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF public.chamada_do_servidor() THEN
    RETURN;
  END IF;
  IF auth.uid() IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.profiles
     WHERE id = auth.uid() AND org_id = p_org AND is_approved AND is_active
  ) THEN
    RETURN;
  END IF;
  RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501';
END;
$function$;

CREATE OR REPLACE FUNCTION public.garantir_infra_do_projeto(p_url text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
DECLARE v_criado text[] := '{}'; v_job record; v_tabela text; v_modelos integer;
BEGIN
  PERFORM public.registrar_url_do_projeto(p_url);
  IF NOT EXISTS (SELECT 1 FROM vault.secrets WHERE name = 'internal_cron_secret') THEN
    PERFORM vault.create_secret(replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''), 'internal_cron_secret', 'Header x-cron-secret que os agendamentos mandam para as functions');
    v_criado := v_criado || 'internal_cron_secret'::text;
  END IF;
  FOR v_job IN SELECT nome, quando, fn FROM public.cron_dispatchers ORDER BY nome LOOP
    IF NOT EXISTS (SELECT 1 FROM cron.job WHERE jobname = v_job.nome) THEN
      PERFORM public.agendar_dispatcher(v_job.nome, v_job.quando, v_job.fn);
      v_criado := v_criado || v_job.nome::text;
    END IF;
  END LOOP;
  IF NOT EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'notify-due-tasks') THEN
    PERFORM cron.schedule('notify-due-tasks', '0 * * * *', 'SELECT public.notify_due_tasks()'); v_criado := v_criado || 'notify-due-tasks'::text;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'notify-stale-conversations') THEN
    PERFORM cron.schedule('notify-stale-conversations', '*/5 * * * *', 'SELECT public.notify_stale_conversations()'); v_criado := v_criado || 'notify-stale-conversations'::text;
  END IF;
  FOREACH v_tabela IN ARRAY ARRAY['contacts', 'deals', 'notifications', 'conversations', 'conversation_messages', 'appointments', 'calls'] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = v_tabela) THEN
      EXECUTE format('ALTER PUBLICATION supabase_realtime ADD TABLE public.%I', v_tabela); v_criado := v_criado || ('realtime:' || v_tabela)::text;
    END IF;
  END LOOP;
  IF NOT EXISTS (SELECT 1 FROM public.library_templates) THEN
    v_modelos := public.semear_biblioteca_modelos(); v_criado := v_criado || ('biblioteca:' || v_modelos)::text;
  END IF;
  RETURN jsonb_build_object('criado', to_jsonb(v_criado));
END; $function$;

CREATE OR REPLACE FUNCTION public.get_handle_new_user_def()
 RETURNS text
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT pg_get_functiondef('public.handle_new_user()'::regprocedure);
$function$;

CREATE OR REPLACE FUNCTION public.get_org_ai_keys(_org_id uuid)
 RETURNS TABLE(service_name text, api_key text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
#variable_conflict use_column
BEGIN
  PERFORM public.exigir_chamada_do_servidor();
  RETURN QUERY
  SELECT DISTINCT ON (r.service_name) r.service_name, s.decrypted_secret
    FROM public.api_keys_registry r
    JOIN public.profiles p ON p.id = r.user_id
    JOIN vault.decrypted_secrets s ON s.id = r.vault_secret_id
   WHERE r.org_id = _org_id
     AND r.service_name IN ('anthropic', 'openai', 'gemini')
     AND COALESCE(r.is_active, true)
     AND p.org_id = _org_id
     AND p.is_approved AND p.is_active
     AND public.has_role(r.user_id, 'admin'::public.app_role)
   ORDER BY r.service_name, r.updated_at DESC NULLS LAST;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_org_api_key(_org_id uuid, _service text)
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
BEGIN
  PERFORM public.exigir_chamada_do_servidor();
  RETURN (
    SELECT s.decrypted_secret
      FROM public.api_keys_registry r
      JOIN vault.decrypted_secrets s ON s.id = r.vault_secret_id
     WHERE r.org_id = _org_id
       AND r.service_name = _service
       AND COALESCE(r.is_active, true)
     ORDER BY r.updated_at DESC NULLS LAST
     LIMIT 1
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_secret(p_name text)
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
BEGIN
  PERFORM public.exigir_chamada_do_servidor();
  RETURN (SELECT s.decrypted_secret FROM vault.decrypted_secrets s WHERE s.name = p_name LIMIT 1);
END; $function$;

CREATE OR REPLACE FUNCTION public.gravar_documento_conhecimento(p_document_id uuid, p_title text, p_content text, p_doc_type text, p_source_url text, p_file_name text, p_fingerprint text, p_status text, p_ingestion_report jsonb, p_error_message text, p_chunks text[])
 RETURNS public.knowledge_documents
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_org UUID := public.current_org_id();
  v_doc public.knowledge_documents;
  v_total INTEGER := coalesce(array_length(p_chunks, 1), 0);
BEGIN
  IF v_org IS NULL THEN RAISE EXCEPTION 'Usuário sem organização' USING ERRCODE = '42501'; END IF;
  IF coalesce(char_length(trim(p_title)), 0) = 0 THEN RAISE EXCEPTION 'O título do material é obrigatório' USING ERRCODE = '22023'; END IF;
  IF char_length(coalesce(p_content, '')) > 220000 OR v_total > 500 THEN RAISE EXCEPTION 'O material passa do limite (220 mil caracteres ou 500 trechos)' USING ERRCODE = '22023'; END IF;
  IF p_doc_type NOT IN ('texto', 'arquivo', 'url', 'faq') OR p_status NOT IN ('processing', 'approved', 'needs_review', 'error', 'archived') THEN
    RAISE EXCEPTION 'Tipo ou status de material inválido' USING ERRCODE = '22023';
  END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(v_org::text || coalesce(p_fingerprint, ''), 0));
  IF p_document_id IS NULL THEN
    IF p_fingerprint IS NOT NULL THEN
      SELECT * INTO v_doc FROM public.knowledge_documents d WHERE d.org_id = v_org AND d.fingerprint = p_fingerprint LIMIT 1;
      IF v_doc.id IS NOT NULL THEN RETURN v_doc; END IF;
    END IF;
    INSERT INTO public.knowledge_documents (org_id, title, content, doc_type, source_url, file_name, fingerprint, status, is_active, ingestion_report, error_message, chunk_count, created_by)
    VALUES (v_org, trim(p_title), coalesce(p_content, ''), p_doc_type, nullif(trim(coalesce(p_source_url, '')), ''), nullif(trim(coalesce(p_file_name, '')), ''),
            p_fingerprint, p_status, p_status = 'approved', coalesce(p_ingestion_report, '{}'::jsonb), nullif(trim(coalesce(p_error_message, '')), ''), v_total, auth.uid())
    RETURNING * INTO v_doc;
  ELSE
    SELECT * INTO v_doc FROM public.knowledge_documents d WHERE d.id = p_document_id AND d.org_id = v_org FOR UPDATE;
    IF v_doc.id IS NULL THEN RAISE EXCEPTION 'Material não encontrado' USING ERRCODE = 'P0002'; END IF;
    UPDATE public.knowledge_documents
       SET title = trim(p_title), content = coalesce(p_content, ''), doc_type = p_doc_type,
           source_url = nullif(trim(coalesce(p_source_url, '')), ''), file_name = nullif(trim(coalesce(p_file_name, '')), ''),
           fingerprint = p_fingerprint, status = p_status, is_active = (p_status = 'approved'),
           ingestion_report = coalesce(p_ingestion_report, '{}'::jsonb), error_message = nullif(trim(coalesce(p_error_message, '')), ''),
           chunk_count = v_total, updated_at = now()
     WHERE id = v_doc.id RETURNING * INTO v_doc;
    DELETE FROM public.knowledge_chunks WHERE document_id = v_doc.id;
  END IF;
  IF v_total > 0 THEN
    INSERT INTO public.knowledge_chunks (org_id, document_id, chunk_index, content)
    SELECT v_org, v_doc.id, ordinal - 1, trecho FROM unnest(p_chunks) WITH ORDINALITY AS t(trecho, ordinal);
  END IF;
  RETURN v_doc;
END;
$function$;

CREATE OR REPLACE FUNCTION public.guardar_tokens_do_gmail()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
BEGIN
  IF COALESCE(NEW.access_token, '') <> '' THEN
    PERFORM public.vault_gravar_por_nome('gmail_access_token:' || NEW.id, NEW.access_token, 'Gmail: access token');
  END IF;
  IF COALESCE(NEW.refresh_token, '') <> '' THEN
    PERFORM public.vault_gravar_por_nome('gmail_refresh_token:' || NEW.id, NEW.refresh_token, 'Gmail: refresh token');
  END IF;
  NEW.access_token := NULL;
  NEW.refresh_token := NULL;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
    DECLARE
      _user_count INTEGER;
      _require_approval BOOLEAN := false;
      _is_first_user BOOLEAN;
    BEGIN
      LOCK TABLE public.profiles IN SHARE ROW EXCLUSIVE MODE;
      SELECT count(*) INTO _user_count FROM public.profiles;
      _is_first_user := (_user_count = 0);
      SELECT (value = 'true') INTO _require_approval
        FROM public.project_config WHERE key = 'require_account_approval';
      _require_approval := COALESCE(_require_approval, true);
      INSERT INTO public.profiles (
        id, email, full_name, avatar_url, status, is_active, is_approved, created_at, updated_at
      ) VALUES (
        NEW.id, NEW.email,
        COALESCE(NEW.raw_user_meta_data->>'full_name', 'Usuário'),
        NEW.raw_user_meta_data->>'avatar_url',
        'offline', true,
        CASE WHEN _is_first_user THEN true WHEN _require_approval THEN false ELSE true END,
        NOW(), NOW()
      )
      ON CONFLICT (id) DO NOTHING;
      INSERT INTO public.user_roles (user_id, role)
      VALUES (NEW.id, CASE WHEN _is_first_user THEN 'admin'::app_role ELSE 'member'::app_role END)
      ON CONFLICT (user_id, role) DO NOTHING;
      RETURN NEW;
    END;
    $function$;

CREATE OR REPLACE FUNCTION public.has_role(_user_id uuid, _role public.app_role)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = _user_id AND role = _role);
$function$;

CREATE OR REPLACE FUNCTION public.incrementar_campanha_voz(p_campaign uuid, p_campo text, p_quanto integer DEFAULT 1)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF p_campo NOT IN ('placed', 'completed', 'failed') THEN RAISE EXCEPTION 'campo inválido'; END IF;
  EXECUTE format('UPDATE public.voice_campaigns SET %I = %I + $1, updated_at = now() WHERE id = $2', p_campo, p_campo) USING p_quanto, p_campaign;
END; $function$;

CREATE OR REPLACE FUNCTION public.instancia_sem_usuarios()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT NOT EXISTS (SELECT 1 FROM public.profiles);
$function$;

CREATE OR REPLACE FUNCTION public.internal_cron_secret()
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
BEGIN
  PERFORM public.exigir_chamada_do_servidor(true);
  RETURN (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'internal_cron_secret' LIMIT 1);
END;
$function$;

CREATE OR REPLACE FUNCTION public.levar_negocios_com_o_contato()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ BEGIN UPDATE deals SET owner_id = NEW.owner_id WHERE contact_id = NEW.id AND status = 'open' AND (owner_id IS NULL OR owner_id IS NOT DISTINCT FROM OLD.owner_id); RETURN NEW; END; $function$;

CREATE OR REPLACE FUNCTION public.listar_modelos_notificacao(p_eventos text[])
 RETURNS TABLE(event_type text, personalizado boolean, title_template text, body_template text, email_subject text, email_html text, whatsapp_text text, whatsapp_template_name text)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  SELECT
    e.evento,
    t.id IS NOT NULL,
    COALESCE(t.title_template, d.title_template),
    COALESCE(t.body_template, d.body_template),
    COALESCE(t.email_subject, d.email_subject),
    COALESCE(t.email_html, d.email_html),
    COALESCE(t.whatsapp_text, d.whatsapp_text),
    t.whatsapp_template_name
  FROM unnest(p_eventos) AS e(evento)
  CROSS JOIN LATERAL public.notification_template_padrao(e.evento) d
  LEFT JOIN public.notification_templates t
    ON t.event_type = e.evento AND t.org_id = public.current_org_id()
$function$;

CREATE OR REPLACE FUNCTION public.meeting_playbooks_updated_at()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$ BEGIN NEW.updated_at := now(); RETURN NEW; END; $function$;

CREATE OR REPLACE FUNCTION public.move_deal_on_reply()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_conv   record;
  v_deal   record;
  v_target record;
BEGIN
  IF NEW.direction <> 'inbound' OR COALESCE(NEW.is_internal_note, false) THEN
    RETURN NEW;
  END IF;

  SELECT id, org_id, contact_id, deal_id, channel, import_id
    INTO v_conv
    FROM conversations
   WHERE id = NEW.conversation_id;

  IF v_conv.id IS NULL
     OR v_conv.import_id IS NOT NULL
     OR COALESCE(v_conv.channel, 'whatsapp') <> 'whatsapp' THEN
    RETURN NEW;
  END IF;

  IF v_conv.deal_id IS NOT NULL THEN
    SELECT id, stage_id INTO v_deal
      FROM deals
     WHERE id = v_conv.deal_id AND status = 'open';
  END IF;
  IF v_deal.id IS NULL AND v_conv.contact_id IS NOT NULL THEN
    SELECT id, stage_id INTO v_deal
      FROM deals
     WHERE contact_id = v_conv.contact_id AND org_id = v_conv.org_id AND status = 'open'
     ORDER BY created_at DESC
     LIMIT 1;
  END IF;

  IF v_deal.id IS NULL OR v_deal.stage_id IS NULL THEN
    RETURN NEW;
  END IF;

  SELECT s.id, s.win_probability
    INTO v_target
    FROM pipeline_stages s
    JOIN pipeline_stages atual ON atual.id = v_deal.stage_id
   WHERE s.org_id = v_conv.org_id
     AND s.pipeline_id = atual.pipeline_id
     AND s.move_on_reply
     AND s.id <> v_deal.stage_id
     AND (
       s.move_on_reply_from_stage_id = v_deal.stage_id
       OR (s.move_on_reply_from_stage_id IS NULL AND atual."order" < s."order")
     )
   ORDER BY (s.move_on_reply_from_stage_id = v_deal.stage_id) DESC, s."order" ASC
   LIMIT 1;

  IF v_target.id IS NULL THEN
    RETURN NEW;
  END IF;

  UPDATE deals
     SET stage_id = v_target.id,
         probability = v_target.win_probability,
         updated_at = now()
   WHERE id = v_deal.id;

  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.mover_negocio(p_deal uuid, p_stage uuid, p_origem text DEFAULT 'sistema'::text, p_motivo text DEFAULT NULL::text, p_trocar_funil boolean DEFAULT false)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_stage RECORD;
  v_funil_atual UUID;
  v_atualizado INTEGER;
BEGIN
  IF NOT public.chamada_do_servidor() AND NOT EXISTS (
    SELECT 1 FROM public.deals d
     WHERE d.id = p_deal AND public.user_belongs_to_org(d.org_id)
       AND (NOT public.carteira_restrita() OR d.owner_id = auth.uid() OR public.ve_contato(d.contact_id))
  ) THEN
    RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501';
  END IF;
  SELECT id, org_id, pipeline_id, win_probability INTO v_stage FROM public.pipeline_stages WHERE id = p_stage;
  IF NOT FOUND THEN RETURN FALSE; END IF;
  IF NOT COALESCE(p_trocar_funil, FALSE) THEN
    SELECT s.pipeline_id INTO v_funil_atual FROM public.deals d JOIN public.pipeline_stages s ON s.id = d.stage_id WHERE d.id = p_deal;
    IF v_funil_atual IS NOT NULL AND v_funil_atual <> v_stage.pipeline_id THEN RETURN FALSE; END IF;
  END IF;
  PERFORM set_config('app.deal_origem', COALESCE(p_origem, 'sistema'), true);
  PERFORM set_config('app.deal_motivo', COALESCE(p_motivo, ''), true);
  UPDATE public.deals SET stage_id = v_stage.id, probability = v_stage.win_probability, updated_at = now()
  WHERE id = p_deal AND org_id = v_stage.org_id AND status = 'open';
  GET DIAGNOSTICS v_atualizado = ROW_COUNT;
  PERFORM set_config('app.deal_origem', '', true);
  PERFORM set_config('app.deal_motivo', '', true);
  RETURN v_atualizado > 0;
END;
$function$;

CREATE OR REPLACE FUNCTION public.mudanca_de_importacao(p_op text, p_novo uuid, p_antigo uuid)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
AS $function$
  SELECT p_novo IS NOT NULL AND (p_op = 'INSERT' OR p_novo IS DISTINCT FROM p_antigo);
$function$;

CREATE OR REPLACE FUNCTION public.negocio_herda_atendente()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.assigned_to IS NULL OR NEW.deal_id IS NULL THEN
    RETURN NEW;
  END IF;
  UPDATE public.deals
     SET owner_id = NEW.assigned_to, updated_at = now()
   WHERE id = NEW.deal_id
     AND owner_id IS NULL
     AND status = 'open';
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.negocio_registra_anuncio(p_org uuid, p_deal uuid, p_campos jsonb, p_origem text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_linhas integer;
BEGIN
  PERFORM public.exigir_chamada_do_servidor();
  UPDATE public.deals
     SET custom_fields = (p_campos || jsonb_build_object('origem', p_origem)) || COALESCE(custom_fields, '{}'::jsonb),
         updated_at = now()
   WHERE id = p_deal
     AND org_id = p_org
     AND COALESCE(custom_fields->>'utm_campaign', '') = '';
  GET DIAGNOSTICS v_linhas = ROW_COUNT;
  RETURN v_linhas > 0;
END;
$function$;

CREATE OR REPLACE FUNCTION public.notification_template_padrao(p_event text)
 RETURNS TABLE(title_template text, body_template text, email_subject text, email_html text, whatsapp_text text)
 LANGUAGE sql
 IMMUTABLE
AS $function$
  SELECT
    '{{title}}'::text,
    '{{body}}'::text,
    '{{title}}'::text,
    '<p>Olá, {{user.first_name}}.</p><p>{{body}}</p><p><a href="{{link}}">Abrir no CRM</a></p>'::text,
    ('*{{title}}*' || E'\n' || '{{body}}' || E'\n' || '{{link}}')::text
$function$;

CREATE OR REPLACE FUNCTION public.notify_agent_at_capacity()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_max integer; v_count integer; v_name text;
BEGIN
  IF (to_jsonb(NEW) ->> 'is_demo') = 'true' THEN RETURN NEW; END IF; -- linha de demonstração não dispara efeito
  IF NEW.assigned_to IS NULL THEN RETURN NEW; END IF;
  IF TG_OP = 'UPDATE' AND NEW.assigned_to IS NOT DISTINCT FROM OLD.assigned_to THEN RETURN NEW; END IF;

  SELECT d.max_conversations_per_agent INTO v_max
  FROM public.channel_distribution_configs d
  WHERE d.org_id = NEW.org_id AND d.channel = NEW.channel;

  IF v_max IS NULL THEN RETURN NEW; END IF;

  SELECT count(*) INTO v_count FROM public.conversations c
  WHERE c.org_id = NEW.org_id AND c.assigned_to = NEW.assigned_to
    AND c.channel = NEW.channel AND c.status <> 'closed';

  IF v_count = v_max THEN
    SELECT full_name INTO v_name FROM public.profiles WHERE id = NEW.assigned_to;
    PERFORM public.notify_org_admins(
      NEW.org_id, 'agente_no_limite', 'Agente no limite',
      format('%s atingiu %s conversas em %s.', COALESCE(v_name,'Um agente'), v_max, NEW.channel),
      'conversation', NEW.id
    );
  END IF;
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.notify_due_tasks()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r RECORD; v_total INTEGER := 0;
BEGIN
  FOR r IN
    SELECT a.id, a.org_id, a.user_id, a.title, a.due_date FROM activities a
    WHERE a.type = 'task' AND a.completed_at IS NULL AND a.user_id IS NOT NULL
      AND NOT a.is_demo -- tarefa de demonstração não avisa ninguém
      AND a.due_date BETWEEN now() AND now() + interval '24 hours'
      AND NOT EXISTS (SELECT 1 FROM notifications n WHERE n.entity_id = a.id AND n.type = 'tarefa_vencendo')
  LOOP
    PERFORM create_notification(r.org_id, r.user_id, 'tarefa_vencendo', 'Tarefa vence em breve',
      '"' || r.title || '" vence ' || to_char(r.due_date AT TIME ZONE 'America/Sao_Paulo', 'DD/MM "às" HH24:MI') || '.', 'activity', r.id);
    v_total := v_total + 1;
  END LOOP;
  RETURN v_total;
END;
$function$;

CREATE OR REPLACE FUNCTION public.notify_org_admins(p_org uuid, p_event_type text, p_title text, p_body text, p_entity_type text, p_entity_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare r record;
begin
  perform public.exigir_servidor_ou_mesma_org(p_org);
  for r in
    select p.id from profiles p join user_roles ur on ur.user_id = p.id
    where p.org_id = p_org and p.is_active and ur.role = 'admin'
  loop
    perform create_notification(p_org, r.id, p_event_type, p_title, p_body, p_entity_type, p_entity_id);
  end loop;
end; $function$;

CREATE OR REPLACE FUNCTION public.notify_stale_conversations()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r record; v_sent integer := 0;
BEGIN
  PERFORM public.exigir_chamada_do_servidor();
  FOR r IN
    SELECT c.id, c.org_id, c.channel, c.assigned_to, c.last_message_at,
           COALESCE(d.offline_timeout_minutes, m.offline_timeout_minutes, 30) AS limite
    FROM public.conversations c
    LEFT JOIN public.channel_distribution_configs d ON d.org_id = c.org_id AND d.channel = c.channel
    LEFT JOIN public.messaging_config m ON m.org_id = c.org_id
    WHERE c.status <> 'closed' AND c.last_message_at IS NOT NULL
      AND NOT c.is_demo -- conversa de demonstração não avisa a equipe
      AND (SELECT cm.direction FROM public.conversation_messages cm WHERE cm.conversation_id = c.id ORDER BY cm.sent_at DESC LIMIT 1) = 'inbound'
      AND c.last_message_at < now() - make_interval(mins => COALESCE(d.offline_timeout_minutes, m.offline_timeout_minutes, 30))
  LOOP
    IF EXISTS (SELECT 1 FROM public.notifications n WHERE n.org_id = r.org_id AND n.type = 'conversa_sem_resposta' AND n.entity_id = r.id AND n.created_at > r.last_message_at) THEN CONTINUE; END IF;
    IF r.assigned_to IS NOT NULL THEN
      PERFORM public.create_notification(r.org_id, r.assigned_to, 'conversa_sem_resposta', 'Conversa sem resposta',
        format('Uma conversa em %s está sem resposta há mais de %s min.', r.channel, r.limite), 'conversation', r.id);
    ELSE
      PERFORM public.notify_org_admins(r.org_id, 'conversa_sem_resposta', 'Conversa sem resposta',
        format('Uma conversa em %s, sem agente, está parada há mais de %s min.', r.channel, r.limite), 'conversation', r.id);
    END IF;
    v_sent := v_sent + 1;
  END LOOP;
  RETURN v_sent;
END; $function$;

CREATE OR REPLACE FUNCTION public.notify_unassigned_conversation()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_mode text;
BEGIN
  IF (to_jsonb(NEW) ->> 'is_demo') = 'true' THEN RETURN NEW; END IF; -- linha de demonstração não dispara efeito
  IF NEW.assigned_to IS NOT NULL THEN RETURN NEW; END IF;

  SELECT COALESCE(
    (SELECT d.distribution_mode::text FROM public.channel_distribution_configs d
      WHERE d.org_id = NEW.org_id AND d.channel = NEW.channel),
    (SELECT m.distribution_mode::text FROM public.messaging_config m WHERE m.org_id = NEW.org_id)
  ) INTO v_mode;

  IF v_mode IS DISTINCT FROM 'round_robin' THEN RETURN NEW; END IF;

  PERFORM public.notify_org_admins(
    NEW.org_id, 'conversa_sem_agente', 'Conversa sem agente',
    format('Nova conversa em %s entrou sem agente disponível.', NEW.channel),
    'conversation', NEW.id
  );
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.org_admin(_org uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.user_belongs_to_org(_org) AND public.has_role(auth.uid(), 'admin'::app_role);
$function$;

CREATE OR REPLACE FUNCTION public.pick_agent_for_channel(p_org uuid, p_channel text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_mode text; v_max integer; v_agent uuid;
BEGIN
  PERFORM public.exigir_servidor_ou_mesma_org(p_org);
  SELECT d.distribution_mode::text, d.max_conversations_per_agent INTO v_mode, v_max
  FROM public.channel_distribution_configs d WHERE d.org_id = p_org AND d.channel = p_channel;
  IF v_mode IS NULL THEN
    SELECT m.distribution_mode::text INTO v_mode FROM public.messaging_config m WHERE m.org_id = p_org;
  END IF;
  IF v_mode IS DISTINCT FROM 'round_robin' THEN RETURN NULL; END IF;
  SELECT p.id INTO v_agent FROM public.profiles p
  WHERE p.org_id = p_org AND p.is_active AND p.is_approved
    AND (COALESCE(array_length(p.assigned_channels, 1), 0) = 0 OR p_channel = ANY(p.assigned_channels))
    AND (v_max IS NULL OR (SELECT count(*) FROM public.conversations c WHERE c.org_id = p_org AND c.assigned_to = p.id AND c.channel = p_channel AND c.status <> 'closed') < v_max)
  ORDER BY (SELECT count(*) FROM public.conversations c WHERE c.org_id = p_org AND c.assigned_to = p.id AND c.status <> 'closed') ASC, p.created_at ASC
  LIMIT 1;
  RETURN v_agent;
END; $function$;

CREATE OR REPLACE FUNCTION public.pick_lead_scoring_rule(p_org uuid, p_event text, p_channel text DEFAULT NULL::text)
 RETURNS integer
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_points integer;
BEGIN
  PERFORM public.exigir_servidor_ou_mesma_org(p_org);
  SELECT r.points INTO v_points FROM public.lead_scoring_rules r
   WHERE r.org_id = p_org AND r.event_type = p_event AND r.is_active AND NOT r.is_demo
    AND (r.channel IS NULL OR r.channel = p_channel)
  ORDER BY (r.channel IS NULL), r.created_at DESC LIMIT 1;
  RETURN v_points;
END; $function$;

CREATE OR REPLACE FUNCTION public.pode_ligar(p_contato uuid, p_negocio uuid, p_conversa uuid, p_meu boolean)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ SELECT (p_contato IS NULL OR public.ve_contato(p_contato)) AND (p_negocio IS NULL OR public.ve_negocio(p_negocio)) AND (p_conversa IS NULL OR public.ve_conversa(p_conversa)) AND (p_contato IS NOT NULL OR p_negocio IS NOT NULL OR p_conversa IS NOT NULL OR COALESCE(p_meu, false)); $function$;

CREATE OR REPLACE FUNCTION public.prevent_profile_privilege_escalation()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  -- Chamadas internas (triggers/service role sem JWT) passam direto.
  IF auth.uid() IS NULL OR public.has_role(auth.uid(), 'admin'::app_role) THEN
    RETURN NEW;
  END IF;

  IF NEW.crm_role IS DISTINCT FROM OLD.crm_role
     OR NEW.is_approved IS DISTINCT FROM OLD.is_approved
     OR NEW.is_active IS DISTINCT FROM OLD.is_active
     OR NEW.org_id IS DISTINCT FROM OLD.org_id
     OR NEW.manager_id IS DISTINCT FROM OLD.manager_id THEN
    RAISE EXCEPTION 'Apenas administradores podem alterar campos de permissão do perfil';
  END IF;

  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.profiles_manager_so_admin()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.manager_id IS DISTINCT FROM OLD.manager_id
     AND NOT public.chamada_do_servidor()
     AND NOT public.has_role(auth.uid(), 'admin'::app_role) THEN
    RAISE EXCEPTION 'Só administradores definem o gerente de um usuário' USING ERRCODE = '42501';
  END IF;
  IF NEW.manager_id IS NOT NULL AND NEW.manager_id = NEW.id THEN
    RAISE EXCEPTION 'Um usuário não pode ser gerente de si mesmo';
  END IF;
  IF NEW.manager_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM profiles g WHERE g.id = NEW.manager_id AND g.org_id IS NOT DISTINCT FROM NEW.org_id) THEN
    RAISE EXCEPTION 'O gerente precisa ser da mesma organização';
  END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.proximo_vendedor_do_rodizio(p_org uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ DECLARE v_vendedor uuid; BEGIN PERFORM pg_advisory_xact_lock(hashtext('rodizio_de_leads'), hashtext(p_org::text)); SELECT p.id INTO v_vendedor FROM profiles p WHERE p.org_id = p_org AND p.is_active AND p.is_approved AND COALESCE(p.crm_role::text, 'agente') = 'agente' AND NOT public.has_role(p.id, 'admin'::app_role) ORDER BY (SELECT max(c.created_at) FROM contacts c WHERE c.owner_id = p.id) ASC NULLS FIRST, p.created_at ASC LIMIT 1; RETURN v_vendedor; END; $function$;

CREATE OR REPLACE FUNCTION public.record_conversation_resolution()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_config record;
BEGIN
  IF NEW.status = 'closed' AND OLD.status IS DISTINCT FROM 'closed' THEN
    NEW.resolved_at := now();

    SELECT resolution_hours, active_channels, is_active
    INTO v_config
    FROM public.sla_configs
    WHERE org_id = NEW.org_id;

    IF FOUND
       AND COALESCE(v_config.is_active, false)
       AND NEW.channel = ANY (COALESCE(v_config.active_channels, ARRAY['whatsapp']))
       AND now() > NEW.created_at + make_interval(hours => v_config.resolution_hours) THEN
      NEW.sla_breached := true;
    END IF;
  ELSIF NEW.status IS DISTINCT FROM 'closed' AND OLD.status = 'closed' THEN
    NEW.resolved_at := NULL;
  END IF;

  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.record_first_response()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_conv     record;
  v_config   record;
  v_minutes  integer;
  v_breached boolean := false;
BEGIN
  IF NEW.direction <> 'outbound' OR COALESCE(NEW.is_internal_note, false) THEN
    RETURN NEW;
  END IF;

  SELECT id, org_id, channel, created_at, first_response_at, import_id
  INTO v_conv
  FROM public.conversations
  WHERE id = NEW.conversation_id
  FOR UPDATE;

  IF v_conv.id IS NULL OR v_conv.first_response_at IS NOT NULL OR v_conv.import_id IS NOT NULL THEN
    RETURN NEW;
  END IF;

  v_minutes := GREATEST(0, floor(extract(epoch FROM (now() - v_conv.created_at)) / 60)::integer);

  SELECT first_response_minutes, active_channels, is_active
  INTO v_config
  FROM public.sla_configs
  WHERE org_id = v_conv.org_id;

  IF FOUND
     AND COALESCE(v_config.is_active, false)
     AND v_conv.channel = ANY (COALESCE(v_config.active_channels, ARRAY['whatsapp']))
     AND v_minutes > v_config.first_response_minutes THEN
    v_breached := true;
  END IF;

  UPDATE public.conversations
  SET first_response_at = now(),
      first_response_minutes = v_minutes,
      sla_breached = sla_breached OR v_breached
  WHERE id = v_conv.id;

  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.registrar_app_url(p_url text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
DECLARE
  v_id uuid;
BEGIN
  PERFORM public.exigir_chamada_do_servidor();
  IF p_url IS NULL OR p_url !~ '^https://' OR p_url ~ 'localhost|127\.0\.0\.1' THEN
    RETURN;
  END IF;
  SELECT id INTO v_id FROM vault.secrets WHERE name = 'app_url';
  IF v_id IS NULL THEN
    PERFORM vault.create_secret(p_url, 'app_url', 'Origem do app publicado, para links em e-mails e mensagens');
  ELSE
    PERFORM vault.update_secret(v_id, p_url);
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.registrar_envio_formulario(p_form uuid)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  UPDATE public.capture_forms SET submissions_count = submissions_count + 1, last_submission_at = now() WHERE id = p_form
$function$;

CREATE OR REPLACE FUNCTION public.registrar_url_do_projeto(p_url text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
DECLARE
  v_url text := rtrim(p_url, '/');
  v_id uuid;
  v_atual text;
BEGIN
  PERFORM public.exigir_chamada_do_servidor();
  IF v_url !~ '^https://[a-z0-9]{20}\.supabase\.co$' THEN
    RAISE EXCEPTION 'URL de projeto inválida: %', p_url;
  END IF;
  SELECT id, decrypted_secret INTO v_id, v_atual
    FROM vault.decrypted_secrets WHERE name = 'project_url' LIMIT 1;
  IF v_id IS NULL THEN
    PERFORM vault.create_secret(v_url, 'project_url', 'Base das functions chamadas pelos agendamentos');
  ELSIF v_atual IS DISTINCT FROM v_url THEN
    PERFORM vault.update_secret(v_id, v_url);
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.renderizar_modelo(p_template text, p_vars jsonb)
 RETURNS text
 LANGUAGE plpgsql
 IMMUTABLE
AS $function$
DECLARE
  v_saida TEXT := COALESCE(p_template, '');
  v_chave TEXT;
  v_valor TEXT;
BEGIN
  FOR v_chave, v_valor IN SELECT key, value #>> '{}' FROM jsonb_each(COALESCE(p_vars, '{}'::jsonb)) LOOP
    v_saida := replace(v_saida, '{{' || v_chave || '}}', COALESCE(v_valor, ''));
  END LOOP;
  RETURN v_saida;
END;
$function$;

CREATE OR REPLACE FUNCTION public.reorder_pipeline_stages(_pipeline_id uuid, _stage_ids uuid[])
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE
  v_total integer;
  v_iguais integer;
BEGIN
  SELECT count(*) INTO v_total FROM pipeline_stages WHERE pipeline_id = _pipeline_id;
  IF v_total = 0 THEN
    RAISE EXCEPTION 'Funil não encontrado.' USING ERRCODE = 'no_data_found';
  END IF;

  SELECT count(DISTINCT s.id) INTO v_iguais
    FROM pipeline_stages s
   WHERE s.pipeline_id = _pipeline_id AND s.id = ANY (_stage_ids);
  IF v_iguais <> v_total OR COALESCE(array_length(_stage_ids, 1), 0) <> v_total THEN
    RAISE EXCEPTION 'A lista de etapas não corresponde às etapas do funil.'
      USING ERRCODE = 'invalid_parameter_value';
  END IF;

  UPDATE pipeline_stages s
     SET "order" = t.posicao - 1
    FROM unnest(_stage_ids) WITH ORDINALITY AS t(id, posicao)
   WHERE s.id = t.id AND s.pipeline_id = _pipeline_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.saude_das_contas()
 RETURNS TABLE(id uuid, ultima_recebida timestamp with time zone, ultima_enviada timestamp with time zone, ultima_falha timestamp with time zone)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT ca.id,
    (SELECT max(cm.sent_at) FROM public.conversations c JOIN public.conversation_messages cm ON cm.conversation_id = c.id WHERE c.channel_account_id = ca.id AND cm.direction = 'inbound') AS ultima_recebida,
    (SELECT max(cm.sent_at) FROM public.conversations c JOIN public.conversation_messages cm ON cm.conversation_id = c.id WHERE c.channel_account_id = ca.id AND cm.direction = 'outbound') AS ultima_enviada,
    (SELECT max(cm.sent_at) FROM public.conversations c JOIN public.conversation_messages cm ON cm.conversation_id = c.id WHERE c.channel_account_id = ca.id AND cm.direction = 'outbound' AND cm.status = 'failed') AS ultima_falha
  FROM public.channel_accounts ca
  WHERE ca.org_id = public.current_org_id() AND public.org_admin(ca.org_id);
$function$;

CREATE OR REPLACE FUNCTION public.schedule_stage_message()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_template TEXT;
  v_delay INTEGER;
BEGIN
  IF (to_jsonb(NEW) ->> 'is_demo') = 'true' THEN RETURN NEW; END IF; -- linha de demonstração não dispara efeito
  IF TG_OP = 'UPDATE' AND NEW.stage_id IS NOT DISTINCT FROM OLD.stage_id THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'UPDATE' THEN
    UPDATE scheduled_messages SET status = 'cancelled'
     WHERE deal_id = NEW.id AND status = 'pending' AND pipeline_stage_id IS NOT NULL AND pipeline_stage_id <> NEW.stage_id;
  END IF;
  IF public.mudanca_de_importacao(TG_OP, NEW.import_id, CASE WHEN TG_OP = 'UPDATE' THEN OLD.import_id END) THEN
    RETURN NEW;
  END IF;
  SELECT auto_message_template, COALESCE(auto_message_delay_hours, 0) INTO v_template, v_delay
    FROM pipeline_stages WHERE id = NEW.stage_id;
  IF v_template IS NULL OR btrim(v_template) = '' OR NEW.contact_id IS NULL THEN
    RETURN NEW;
  END IF;
  IF EXISTS (SELECT 1 FROM scheduled_messages WHERE deal_id = NEW.id AND pipeline_stage_id = NEW.stage_id AND status = 'pending') THEN
    RETURN NEW;
  END IF;
  INSERT INTO scheduled_messages (org_id, contact_id, deal_id, pipeline_stage_id, message, scheduled_at)
  VALUES (NEW.org_id, NEW.contact_id, NEW.id, NEW.stage_id, v_template, now() + make_interval(hours => v_delay));
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.seed_default_pipeline()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _pipeline_id UUID;
BEGIN
  INSERT INTO public.pipelines (org_id, name, is_default)
  VALUES (NEW.id, 'Pipeline principal', true) RETURNING id INTO _pipeline_id;

  INSERT INTO public.pipeline_stages (org_id, pipeline_id, name, color, win_probability, "order") VALUES
    (NEW.id, _pipeline_id, 'Prospecção',   '#0A1F3B', 10,  0),
    (NEW.id, _pipeline_id, 'Qualificação', '#1E3A5F', 25,  1),
    (NEW.id, _pipeline_id, 'Proposta',     '#2A4A6E', 50,  2),
    (NEW.id, _pipeline_id, 'Negociação',   '#667085', 75,  3),
    (NEW.id, _pipeline_id, 'Fechamento',   '#475467', 100, 4);

  INSERT INTO public.loss_reasons (org_id, label, "order") VALUES
    (NEW.id, 'Preço', 0), (NEW.id, 'Escolheu concorrente', 1), (NEW.id, 'Sem orçamento', 2),
    (NEW.id, 'Sem resposta', 3), (NEW.id, 'Fora do perfil', 4), (NEW.id, 'Timing inadequado', 5);
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.seed_default_scoring_rules()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  INSERT INTO public.lead_scoring_rules (org_id, event_type, label, points, channel, is_active) VALUES
    (NEW.id, 'message_received', 'Mensagem recebida', 5, NULL, true),
    (NEW.id, 'message_received', 'Mensagem recebida via Instagram', 8, 'instagram', true),
    (NEW.id, 'conversation_started', 'Nova conversa iniciada', 10, NULL, true),
    (NEW.id, 'form_submitted', 'Formulário de captura preenchido', 15, NULL, true),
    (NEW.id, 'deal_created', 'Negócio criado', 20, NULL, true),
    (NEW.id, 'email_opened', 'Email aberto', 3, NULL, true),
    (NEW.id, 'email_clicked', 'Link de email clicado', 5, NULL, true),
    (NEW.id, 'ai_qualified', 'IA qualificou o lead na conversa', 15, NULL, true)
  ON CONFLICT DO NOTHING;
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.segredo_conexao_crm(p_connection uuid)
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
BEGIN
  PERFORM public.exigir_chamada_do_servidor();
  RETURN (
    SELECT s.decrypted_secret
      FROM public.crm_connections c
      JOIN vault.decrypted_secrets s ON s.id = c.vault_secret_id
     WHERE c.id = p_connection
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.semear_biblioteca_modelos()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_inseridos integer;
BEGIN
  INSERT INTO public.library_templates
    (category, subcategory, title, description, preview, content, tags, sort_order)
  VALUES
  ('email_sequence', 'boas_vindas',
   'Boas-vindas ao novo lead',
   'Sequência de 3 emails para apresentar sua empresa a um lead recém-captado. Tom consultivo, foco em valor, sem pressão de venda.',
   'Assunto: Bem-vindo! Aqui está o que preparamos para você',
   '{
     "steps": [
       {
         "order": 1,
         "delay_days": 0,
         "subject": "Bem-vindo! Aqui está o que preparamos para você",
         "body": "Olá {{contact.first_name}},\n\nFicamos muito felizes em ter você aqui.\n\nNos próximos dias vou te mostrar como empresas como a sua estão usando [solução] para [resultado principal].\n\nSe tiver qualquer dúvida, é só responder este email.\n\nAbraços,\n{{user.first_name}}"
       },
       {
         "order": 2,
         "delay_days": 2,
         "subject": "Como [empresa similar] conseguiu [resultado] em 30 dias",
         "body": "Olá {{contact.first_name}},\n\nQuero te contar uma história rápida.\n\n[Nome da empresa], do setor de [setor], estava enfrentando [problema comum]. Em 30 dias usando [solução], eles conseguiram [resultado concreto].\n\nO que mudou? [Explicação simples em 2-3 linhas].\n\nVocê gostaria de entender como isso se aplica ao seu caso?\n\nAbraços,\n{{user.first_name}}"
       },
       {
         "order": 3,
         "delay_days": 5,
         "subject": "Um convite para você",
         "body": "Olá {{contact.first_name}},\n\nEsta é minha última mensagem desta sequência — não quero encher sua caixa de entrada.\n\nSe fizer sentido, adoraria ter 20 minutos para entender melhor o seu momento e ver se consigo ajudar.\n\nSe não for o momento certo, sem problema. Fico à disposição quando precisar.\n\n[Link de agendamento]\n\nAbraços,\n{{user.first_name}}"
       }
     ]
   }',
   ARRAY['boas-vindas', 'prospecção', 'lead novo'],
   10),
  ('email_sequence', 'nutricao',
   'Nutrição de lead — Educação e valor',
   'Sequência de 5 emails para educar o lead sobre o problema que você resolve. Ideal para leads que ainda estão na fase de consciência.',
   'Assunto: Você sabia que [problema] custa [impacto] para empresas do seu porte?',
   '{
     "steps": [
       {
         "order": 1,
         "delay_days": 0,
         "subject": "Você sabia que [problema] custa [impacto] para empresas do seu porte?",
         "body": "Olá {{contact.first_name}},\n\nUma pesquisa recente mostrou que empresas do setor de [setor] perdem em média [valor/tempo] por ano por causa de [problema].\n\nNos próximos emails vou te mostrar por que isso acontece e o que as empresas mais eficientes estão fazendo diferente.\n\nAbraços,\n{{user.first_name}}"
       },
       {
         "order": 2,
         "delay_days": 3,
         "subject": "Por que [problema] é mais difícil de resolver do que parece",
         "body": "Olá {{contact.first_name}},\n\nA maioria das empresas tenta resolver [problema] fazendo [abordagem comum]. O resultado?\n\n[Consequência 1]\n[Consequência 2]\n[Consequência 3]\n\nO problema não é falta de esforço — é falta de [insight principal].\n\nAmanhã te mostro como as empresas que resolveram isso pensaram diferente.\n\nAbraços,\n{{user.first_name}}"
       },
       {
         "order": 3,
         "delay_days": 6,
         "subject": "A virada: o que empresas líderes fazem diferente",
         "body": "Olá {{contact.first_name}},\n\nAs empresas que resolveram [problema] têm uma coisa em comum: elas [insight/abordagem diferente].\n\nEm vez de [abordagem antiga], elas [abordagem nova].\n\nO resultado prático: [benefício 1], [benefício 2] e [benefício 3].\n\nAbraços,\n{{user.first_name}}"
       },
       {
         "order": 4,
         "delay_days": 10,
         "subject": "Case: como [empresa] saiu de [situação A] para [situação B]",
         "body": "Olá {{contact.first_name}},\n\n[Nome], da [Empresa], estava exatamente na mesma situação que você pode estar agora.\n\n[Descrição do problema em 2 linhas]\n\nO que eles fizeram:\n1. [Passo 1]\n2. [Passo 2]\n3. [Passo 3]\n\nResultado em [prazo]: [resultado concreto com número].\n\nAbraços,\n{{user.first_name}}"
       },
       {
         "order": 5,
         "delay_days": 14,
         "subject": "Próximo passo — quando fizer sentido para você",
         "body": "Olá {{contact.first_name}},\n\nNos últimos dias compartilhei bastante sobre [tema]. Espero que tenha sido útil.\n\nSe quiser entender como isso se aplica especificamente ao seu caso, posso reservar 30 minutos para uma conversa sem compromisso.\n\n[Link de agendamento]\n\nSe preferir continuar recebendo conteúdo antes, sem problema — fico à disposição.\n\nAbraços,\n{{user.first_name}}"
       }
     ]
   }',
   ARRAY['nutrição', 'educação', 'mid-funnel'],
   20),
  ('email_sequence', 'reengajamento',
   'Reengajamento de lead frio',
   'Sequência de 3 emails para retomar contato com leads que pararam de responder. Tom direto, sem rodeios.',
   'Assunto: Ainda faz sentido conversar?',
   '{
     "steps": [
       {
         "order": 1,
         "delay_days": 0,
         "subject": "Ainda faz sentido conversar, {{contact.first_name}}?",
         "body": "Olá {{contact.first_name}},\n\nFaz um tempo que não nos falamos. Queria checar se [problema que discutimos] ainda é uma prioridade para você.\n\nSe o momento mudou, tudo bem — é só me falar e não entro mais em contato.\n\nSe ainda faz sentido, adoraria retomar.\n\nAbraços,\n{{user.first_name}}"
       },
       {
         "order": 2,
         "delay_days": 5,
         "subject": "Algo mudou desde a última vez que conversamos?",
         "body": "Olá {{contact.first_name}},\n\nDesde que conversamos, muita coisa pode ter mudado. Novos projetos, novas prioridades, novo momento.\n\nSe [problema] voltou a ser relevante, seria ótimo conversar. Tenho algumas ideias novas que podem fazer sentido para o seu contexto.\n\n[Link de agendamento]\n\nAbraços,\n{{user.first_name}}"
       },
       {
         "order": 3,
         "delay_days": 10,
         "subject": "Última mensagem",
         "body": "Olá {{contact.first_name}},\n\nEsta é minha última tentativa de contato. Não quero incomodar.\n\nSe em algum momento fizer sentido conversar, pode me encontrar aqui: [link ou email].\n\nDesejo muito sucesso no que estiver construindo.\n\nAbraços,\n{{user.first_name}}"
       }
     ]
   }',
   ARRAY['reengajamento', 'lead frio', 'breakup'],
   30),
  ('email_sequence', 'pos_venda',
   'Follow-up pós-reunião',
   'Sequência de 3 emails para manter o momentum depois de uma reunião comercial. Do resumo até o fechamento.',
   'Assunto: Resumo da nossa conversa de hoje',
   '{
     "steps": [
       {
         "order": 1,
         "delay_days": 0,
         "subject": "Resumo da nossa conversa de hoje",
         "body": "Olá {{contact.first_name}},\n\nFoi ótimo conversar hoje. Seguem os pontos principais:\n\n✅ [Ponto 1 discutido]\n✅ [Ponto 2 discutido]\n✅ [Próximo passo combinado]\n\nConforme combinamos, [próximo passo específico] acontece até [data].\n\nQualquer dúvida, pode me chamar.\n\nAbraços,\n{{user.first_name}}"
       },
       {
         "order": 2,
         "delay_days": 3,
         "subject": "Sobre [próximo passo da proposta]",
         "body": "Olá {{contact.first_name}},\n\nQueria dar um alô e ver se surgiu alguma dúvida depois da nossa conversa.\n\nSe precisar de mais informações ou quiser ajustar algum ponto da proposta, é só falar.\n\nAbraços,\n{{user.first_name}}"
       },
       {
         "order": 3,
         "delay_days": 7,
         "subject": "Como posso ajudar na decisão?",
         "body": "Olá {{contact.first_name}},\n\nSei que decisões assim envolvem várias pessoas e etapas. Queria saber se há algo que eu possa fazer para facilitar o processo interno de vocês.\n\nPosso preparar uma apresentação resumida para outros stakeholders, detalhar algum ponto específico ou ajustar a proposta se necessário.\n\nComo posso ajudar?\n\nAbraços,\n{{user.first_name}}"
       }
     ]
   }',
   ARRAY['pós-reunião', 'proposta', 'fechamento'],
   40),
  ('email_template', 'prospeccao',
   'Email de prospecção fria — Abordagem por problema',
   'Email de primeiro contato focado no problema do lead, não no produto. Taxa de resposta acima da média para cold outreach.',
   'Assunto: [Empresa] + [Seu nome] — 2 minutos?',
   '{
     "subject": "{{contact.company}} + {{user.first_name}} — 2 minutos?",
     "body": "Olá {{contact.first_name}},\n\nVi que a {{contact.company}} [observação específica sobre a empresa — crescimento, produto novo, contratação].\n\nEmpresas nessa fase geralmente enfrentam [problema específico]. É algo que vocês estão lidando?\n\nAjudei [empresa similar] a resolver isso em [prazo] e achei que poderia fazer sentido conversar.\n\nVale um papo rápido?\n\n[Seu nome]\n[Cargo] | [Empresa]"
   }',
   ARRAY['cold email', 'prospecção', 'primeiro contato'],
   10),
  ('email_template', 'pos_venda',
   'Email de pesquisa de satisfação pós-venda',
   'Email simples e direto para coletar feedback após a entrega. Tom pessoal, sem formulário complexo.',
   'Assunto: Como foi a experiência com a gente?',
   '{
     "subject": "Como foi a experiência com a gente, {{contact.first_name}}?",
     "body": "Olá {{contact.first_name}},\n\nFaz [prazo] desde que [produto/serviço] entrou em operação em vocês.\n\nQueria saber: como está sendo a experiência?\n\nDe 0 a 10, qual a chance de você recomendar [empresa] para um colega ou parceiro?\n\nQualquer feedback, positivo ou negativo, me ajuda muito a melhorar.\n\nObrigado,\n{{user.first_name}}"
   }',
   ARRAY['pós-venda', 'NPS', 'satisfação'],
   20),
  ('email_template', 'retencao',
   'Email de renovação antecipada',
   'Abordagem de renovação 60 dias antes do vencimento. Foco em valor entregue, não em urgência.',
   'Assunto: Sua renovação se aproxima — e tenho boas novidades',
   '{
     "subject": "Sua renovação se aproxima — e tenho boas novidades, {{contact.first_name}}",
     "body": "Olá {{contact.first_name}},\n\nSeu contrato vence em [data]. Antes de falar de renovação, queria fazer um balanço rápido do que construímos juntos:\n\n📊 [Resultado 1 com número]\n📊 [Resultado 2 com número]\n📊 [Resultado 3 com número]\n\nPara o próximo ciclo, temos [novidade/melhoria] que vai [benefício adicional].\n\nPodemos conversar sobre a renovação e o que vem por aí?\n\n[Link de agendamento]\n\nAbraços,\n{{user.first_name}}"
   }',
   ARRAY['renovação', 'retenção', 'upsell'],
   30),
  ('followup', 'nutricao',
   'Follow-up padrão — 3 tentativas',
   'Régua simples e eficaz para leads que pararam de responder no WhatsApp. 3 tentativas em 7 dias, tom progressivamente mais direto.',
   'Mensagem 1: Oi {{contact.first_name}}, tudo bem? Vi que você...',
   '{
     "max_attempts": 3,
     "on_limit_reached": "notify_agent",
     "steps": [
       {
         "order": 1,
         "delay_hours": 24,
         "message": "Oi {{contact.first_name}}, tudo bem? 😊\n\nVi que você ainda não teve chance de ver minha última mensagem. Queria saber se surgiu alguma dúvida sobre [produto/serviço].\n\nEstou por aqui!"
       },
       {
         "order": 2,
         "delay_hours": 72,
         "message": "Olá {{contact.first_name}}!\n\nTentei falar com você nos últimos dias. Sei que o dia a dia é corrido.\n\nSe quiser conversar sobre [assunto], é só me dar um alô. Se não for o momento certo, sem problema também! 🙂"
       },
       {
         "order": 3,
         "delay_hours": 168,
         "message": "Oi {{contact.first_name}}, vou deixar você tranquilo por aqui.\n\nSe em algum momento quiser retomar a conversa sobre [assunto], pode me chamar quando quiser.\n\nBom sucesso! 👋"
       }
     ]
   }',
   ARRAY['follow-up', 'WhatsApp', 'lead'],
   10),
  ('followup', 'prospeccao',
   'Follow-up agressivo — 5 tentativas',
   'Régua mais persistente para leads de alto valor. 5 tentativas em 14 dias com variação de abordagem.',
   'Mensagem 1: Oi {{contact.first_name}}! Queria verificar se você recebeu...',
   '{
     "max_attempts": 5,
     "on_limit_reached": "both",
     "steps": [
       {
         "order": 1,
         "delay_hours": 2,
         "message": "Oi {{contact.first_name}}! Queria verificar se você recebeu minha mensagem anterior sobre [assunto]. 😊"
       },
       {
         "order": 2,
         "delay_hours": 24,
         "message": "Olá {{contact.first_name}}! Tentando falar com você sobre [assunto]. Vale muito a conversa — [benefício rápido em uma linha]. Tem 5 minutinhos esta semana?"
       },
       {
         "order": 3,
         "delay_hours": 72,
         "message": "{{contact.first_name}}, sei que você deve estar cheio de mensagens 😅\n\nSó queria compartilhar: [resultado/case rápido] que pode ser relevante para você. Vale dar uma olhada?"
       },
       {
         "order": 4,
         "delay_hours": 120,
         "message": "Oi {{contact.first_name}}! Última tentativa por aqui 😊\n\nSe [assunto] não for prioridade agora, tudo bem! Mas se quiser conversar quando o momento certo chegar, é só me chamar.\n\nBom sucesso!"
       },
       {
         "order": 5,
         "delay_hours": 168,
         "message": "{{contact.first_name}}, encerrando por aqui. Se um dia fizer sentido conversar sobre [assunto], estarei disponível. Cuide-se! 👋"
       }
     ]
   }',
   ARRAY['follow-up', 'WhatsApp', 'high-value', 'agressivo'],
   20),
  ('followup', 'pos_venda',
   'Follow-up pós-venda — Check-in de sucesso',
   'Sequência para acompanhar clientes nos primeiros 30 dias após a compra. Foco em onboarding e satisfação.',
   'Mensagem 1: Oi {{contact.first_name}}! Passando para saber como está sendo...',
   '{
     "max_attempts": 3,
     "on_limit_reached": "notify_agent",
     "steps": [
       {
         "order": 1,
         "delay_hours": 48,
         "message": "Oi {{contact.first_name}}! 😊 Passando para saber como está sendo a experiência com [produto/serviço].\n\nTem alguma dúvida ou algo que posso ajudar?"
       },
       {
         "order": 2,
         "delay_hours": 168,
         "message": "Olá {{contact.first_name}}! Faz uma semana que você começou a usar [produto/serviço].\n\nComo está indo? Está conseguindo [resultado esperado]? Me conta! 🙂"
       },
       {
         "order": 3,
         "delay_hours": 504,
         "message": "Oi {{contact.first_name}}! Já faz um mês com a gente. 🎉\n\nQueria saber: o que está funcionando bem e o que poderíamos melhorar?\n\nSeu feedback é muito importante para nós!"
       }
     ]
   }',
   ARRAY['follow-up', 'pós-venda', 'onboarding', 'sucesso do cliente'],
   30),
  ('automation', 'geral',
   'Mover deal ao responder email',
   'Quando um contato responde a um email, o deal vinculado avança automaticamente para a próxima etapa do pipeline.',
   'Gatilho: Email recebido → Ação: Mover deal para próxima etapa',
   '{
     "trigger": {
       "type": "email_received",
       "label": "Email recebido de contato"
     },
     "conditions": [
       {
         "field": "contact.deal_id",
         "operator": "is_not_null",
         "label": "Contato tem deal vinculado"
       }
     ],
     "actions": [
       {
         "type": "move_deal_to_next_stage",
         "label": "Mover deal para próxima etapa"
       },
       {
         "type": "create_activity",
         "label": "Registrar atividade: Email recebido",
         "params": {
           "type": "email",
           "title": "Email recebido de {{contact.first_name}}"
         }
       }
     ]
   }',
   ARRAY['automação', 'deal', 'email', 'pipeline'],
   10),
  ('automation', 'nutricao',
   'Criar tarefa quando deal entra em Proposta',
   'Automaticamente cria uma tarefa de acompanhamento para o responsável quando um deal chega na etapa de Proposta.',
   'Gatilho: Deal entra em etapa "Proposta" → Ação: Criar tarefa de follow-up',
   '{
     "trigger": {
       "type": "deal_stage_changed",
       "label": "Deal mudou de etapa"
     },
     "conditions": [
       {
         "field": "deal.stage.name",
         "operator": "equals",
         "value": "Proposta",
         "label": "Etapa é Proposta"
       }
     ],
     "actions": [
       {
         "type": "create_activity",
         "label": "Criar tarefa de follow-up em 2 dias",
         "params": {
           "type": "task",
           "title": "Follow-up proposta — {{deal.title}}",
           "due_days": 2,
           "assign_to": "deal_owner"
         }
       }
     ]
   }',
   ARRAY['automação', 'proposta', 'tarefa', 'follow-up'],
   20),
  ('automation', 'retencao',
   'Alertar gerente quando deal fica parado',
   'Notifica o gerente responsável quando um deal fica sem atualização por mais de 7 dias.',
   'Gatilho: Deal sem atualização há 7 dias → Ação: Notificar gerente',
   '{
     "trigger": {
       "type": "deal_stale",
       "label": "Deal sem atualização",
       "params": { "days_inactive": 7 }
     },
     "conditions": [
       {
         "field": "deal.status",
         "operator": "equals",
         "value": "open",
         "label": "Deal ainda está em aberto"
       }
     ],
     "actions": [
       {
         "type": "notify_user",
         "label": "Notificar gerente do responsável",
         "params": {
           "target": "deal_owner_manager",
           "message": "O deal {{deal.title}} está sem atualização há 7 dias. Responsável: {{deal.owner.name}}."
         }
       }
     ]
   }',
   ARRAY['automação', 'alerta', 'gerente', 'pipeline parado'],
   30),
  ('automation', 'boas_vindas',
   'Boas-vindas automático para novo lead',
   'Envia um email de boas-vindas automaticamente quando um novo contato é criado com status lead.',
   'Gatilho: Novo contato criado com status lead → Ação: Enviar email de boas-vindas',
   '{
     "trigger": {
       "type": "contact_created",
       "label": "Novo contato criado"
     },
     "conditions": [
       {
         "field": "contact.status",
         "operator": "equals",
         "value": "lead",
         "label": "Status é lead"
       }
     ],
     "actions": [
       {
         "type": "send_email",
         "label": "Enviar email de boas-vindas",
         "params": {
           "template": "boas_vindas_lead"
         }
       },
       {
         "type": "create_activity",
         "label": "Registrar primeiro contato",
         "params": {
           "type": "email",
           "title": "Email de boas-vindas enviado"
         }
       }
     ]
   }',
   ARRAY['automação', 'boas-vindas', 'lead', 'primeiro contato'],
   40),
  ('ai_faq', 'geral',
   'Perguntas frequentes — Processo de vendas',
   'Conjunto de FAQs para guiar a IA nos principais momentos do processo de vendas: preço, prazo, suporte e diferencial.',
   'P: Quanto custa? R: Nossos planos começam em...',
   '{
     "faqs": [
       {
         "question": "Quanto custa?",
         "answer": "Nossos planos começam em [valor]. O valor final depende do tamanho do time e das funcionalidades que você precisa. Posso te passar mais detalhes ou agendar uma conversa com nosso time comercial?"
       },
       {
         "question": "Vocês têm período de teste?",
         "answer": "Sim! Oferecemos [X dias] de teste gratuito sem precisar de cartão de crédito. Você pode testar todas as funcionalidades sem compromisso."
       },
       {
         "question": "Quanto tempo leva para implementar?",
         "answer": "A implementação básica leva em média [prazo]. Para integrações mais complexas, pode variar. Nossa equipe acompanha todo o processo."
       },
       {
         "question": "Vocês têm suporte em português?",
         "answer": "Sim, todo o nosso suporte é em português, em horário comercial de segunda a sexta."
       },
       {
         "question": "Posso cancelar a qualquer momento?",
         "answer": "Sim, sem fidelidade. Você pode cancelar quando quiser sem multa."
       },
       {
         "question": "O que diferencia vocês dos concorrentes?",
         "answer": "[Diferencial 1], [Diferencial 2] e [Diferencial 3]. Mas a melhor forma de entender é conversando sobre o seu caso específico — posso agendar uma demonstração?"
       }
     ]
   }',
   ARRAY['FAQ', 'vendas', 'preço', 'suporte'],
   10),
  ('ai_objection', 'geral',
   'Objeções comuns em vendas B2B',
   'As 6 objeções mais frequentes em vendas consultivas e como contorná-las de forma honesta e eficaz.',
   'Objeção: Está caro. Resposta: Entendo. Podemos olhar juntos...',
   '{
     "objections": [
       {
         "objection": "Está caro",
         "response": "Entendo. Quando você diz caro, está comparando com alguma solução específica ou é o investimento total que está acima do orçamento? Quero entender melhor para ver se consigo ajudar."
       },
       {
         "objection": "Não tenho orçamento agora",
         "response": "Faz sentido. Quando costuma revisar o orçamento? Posso te mandar informações que ajudem a montar o case interno quando chegar esse momento."
       },
       {
         "objection": "Preciso pensar",
         "response": "Claro, é uma decisão importante. O que falta para você se sentir mais confortável? Às vezes é uma dúvida específica que ainda não respondemos."
       },
       {
         "objection": "Já temos uma solução",
         "response": "Ótimo! Como está sendo a experiência? Pergunto porque muitos clientes vieram de soluções similares e o que os motivou foi [diferencial específico]. Mas se está funcionando bem, faz sentido manter."
       },
       {
         "objection": "Não é o momento certo",
         "response": "Entendo. O que precisaria mudar para ser o momento certo? Assim consigo te ajudar melhor quando chegar lá."
       },
       {
         "objection": "Preciso consultar outras pessoas",
         "response": "Faz todo sentido. Posso preparar algo que facilite essa conversa interna? Um resumo dos pontos principais ou uma proposta formal, por exemplo."
       }
     ]
   }',
   ARRAY['objeções', 'vendas B2B', 'consultivo'],
   10)
  ON CONFLICT (category, title) DO NOTHING
  ;
  GET DIAGNOSTICS v_inseridos = ROW_COUNT;
  RETURN v_inseridos;
END;
$function$;

CREATE OR REPLACE FUNCTION public.set_default_pipeline(_pipeline_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE
  v_org uuid;
BEGIN
  SELECT org_id INTO v_org FROM pipelines WHERE id = _pipeline_id;
  IF v_org IS NULL THEN
    RAISE EXCEPTION 'Funil não encontrado.' USING ERRCODE = 'no_data_found';
  END IF;
  UPDATE pipelines SET is_default = false WHERE org_id = v_org AND is_default AND id <> _pipeline_id;
  UPDATE pipelines SET is_default = true WHERE id = _pipeline_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.set_secret(p_name text, p_value text, p_description text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
BEGIN
  PERFORM public.exigir_chamada_do_servidor();
  RETURN public.create_secret(p_value, p_name, p_description);
END; $function$;

CREATE OR REPLACE FUNCTION public.sincronizar_conta_evolution()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO public.channel_accounts (org_id, provider, channel, evolution_config_id, label, is_active)
    VALUES (NEW.org_id, 'evolution', 'whatsapp', NEW.id, COALESCE(NULLIF(NEW.display_name, ''), NEW.instance_name), NEW.is_active)
    ON CONFLICT (evolution_config_id) DO NOTHING;
  ELSIF NEW.is_active IS DISTINCT FROM OLD.is_active THEN
    UPDATE public.channel_accounts SET is_active = NEW.is_active WHERE evolution_config_id = NEW.id;
  END IF;
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.sincronizar_conta_meta()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO public.channel_accounts (org_id, provider, channel, meta_config_id, label, is_active)
    VALUES (NEW.org_id, 'meta_official', 'whatsapp', NEW.id, COALESCE(NULLIF(NEW.display_name, ''), NEW.phone_number, NEW.phone_number_id), NEW.is_active)
    ON CONFLICT (meta_config_id) DO NOTHING;
  ELSIF NEW.is_active IS DISTINCT FROM OLD.is_active THEN
    UPDATE public.channel_accounts SET is_active = NEW.is_active WHERE meta_config_id = NEW.id;
  END IF;
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.subido_touch_updated_at()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin new.updated_at = now(); return new; end $function$;

CREATE OR REPLACE FUNCTION public.tg_appointment_activity()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_titulo TEXT; v_id UUID;
BEGIN
  NEW.updated_at := now();
  v_titulo := CASE NEW.status WHEN 'cancelled' THEN 'Reunião cancelada: ' || NEW.title WHEN 'no_show' THEN 'Não compareceu: ' || NEW.title WHEN 'completed' THEN 'Reunião realizada: ' || NEW.title ELSE 'Reunião: ' || NEW.title END;
  IF TG_OP = 'INSERT' OR NEW.activity_id IS NULL THEN
    INSERT INTO public.activities (org_id, type, title, body, contact_id, deal_id, user_id, due_date, completed_at, is_demo)
    VALUES (NEW.org_id, 'meeting', v_titulo, NEW.description, NEW.contact_id, NEW.deal_id, NEW.owner_id, NEW.starts_at, CASE WHEN NEW.status IN ('completed', 'no_show', 'cancelled') THEN now() ELSE NULL END, NEW.is_demo)
    RETURNING id INTO v_id;
    NEW.activity_id := v_id;
  ELSE
    UPDATE public.activities SET title = v_titulo, body = NEW.description, contact_id = NEW.contact_id, deal_id = NEW.deal_id, user_id = NEW.owner_id, due_date = NEW.starts_at,
      completed_at = CASE WHEN NEW.status IN ('completed', 'no_show', 'cancelled') THEN coalesce(completed_at, now()) ELSE NULL END
    WHERE id = NEW.activity_id;
  END IF;
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.tg_appointment_eventos()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_quando TEXT;
BEGIN
  IF (to_jsonb(NEW) ->> 'is_demo') = 'true' THEN RETURN NEW; END IF; -- linha de demonstração não dispara efeito
  v_quando := to_char(NEW.starts_at AT TIME ZONE NEW.timezone, 'DD/MM "às" HH24:MI');
  IF TG_OP = 'INSERT' AND NEW.owner_id IS NOT NULL AND NEW.owner_id IS DISTINCT FROM auth.uid() THEN
    PERFORM create_notification(NEW.org_id, NEW.owner_id, 'reuniao_agendada', 'Reunião agendada: ' || NEW.title,
      'Marcada para ' || v_quando || CASE NEW.source WHEN 'ia' THEN ' pela IA' WHEN 'calcom' THEN ' pelo Cal.com' ELSE '' END || '.', 'appointment', NEW.id);
  END IF;
  IF TG_OP = 'INSERT' THEN
    PERFORM enqueue_automations(NEW.org_id, 'appointment_scheduled', jsonb_build_object('id', NEW.id, 'contact_id', NEW.contact_id, 'deal_id', NEW.deal_id, 'starts_at', NEW.starts_at, 'source', NEW.source));
  END IF;
  IF TG_OP = 'UPDATE' AND NEW.status = 'no_show' AND OLD.status IS DISTINCT FROM 'no_show' THEN
    IF NEW.owner_id IS NOT NULL THEN
      PERFORM create_notification(NEW.org_id, NEW.owner_id, 'reuniao_no_show', 'Não compareceu: ' || NEW.title, 'O contato não apareceu na reunião de ' || v_quando || '.', 'appointment', NEW.id);
    END IF;
    PERFORM enqueue_automations(NEW.org_id, 'appointment_no_show', jsonb_build_object('id', NEW.id, 'contact_id', NEW.contact_id, 'deal_id', NEW.deal_id, 'starts_at', NEW.starts_at));
  END IF;
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.tg_assistente_conversas_teto()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  DELETE FROM public.assistente_conversas
  WHERE user_id = NEW.user_id
    AND id NOT IN (
      SELECT id FROM public.assistente_conversas
      WHERE user_id = NEW.user_id
      ORDER BY updated_at DESC
      LIMIT 100
    );
  RETURN NULL;
END;
$function$;

CREATE OR REPLACE FUNCTION public.tg_call_activity()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_id UUID; v_titulo TEXT;
BEGIN
  NEW.updated_at := now();
  IF NEW.status IN ('completed', 'busy', 'failed', 'no_answer', 'canceled') AND NEW.activity_id IS NULL AND NEW.contact_id IS NOT NULL THEN
    v_titulo := CASE NEW.direction WHEN 'inbound' THEN 'Ligação recebida' ELSE 'Ligação feita pela IA' END
      || CASE NEW.status WHEN 'completed' THEN '' WHEN 'no_answer' THEN ' (não atendeu)' WHEN 'busy' THEN ' (ocupado)' ELSE ' (' || NEW.status || ')' END;
    INSERT INTO public.activities (org_id, type, title, body, contact_id, deal_id, user_id, due_date, completed_at, is_demo)
    VALUES (NEW.org_id, 'call', v_titulo, NEW.summary, NEW.contact_id, NEW.deal_id, NEW.created_by, coalesce(NEW.started_at, NEW.created_at), now(), NEW.is_demo)
    RETURNING id INTO v_id;
    NEW.activity_id := v_id;
  ELSIF NEW.activity_id IS NOT NULL AND NEW.summary IS DISTINCT FROM OLD.summary THEN
    UPDATE public.activities SET body = NEW.summary WHERE id = NEW.activity_id;
  END IF;
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.tg_deal_closed_at()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.status IN ('won', 'lost') THEN
    IF TG_OP = 'INSERT' THEN
      NEW.closed_at := COALESCE(NEW.closed_at, now());
    ELSIF OLD.status IS DISTINCT FROM NEW.status THEN
      NEW.closed_at := now();
    ELSE
      NEW.closed_at := COALESCE(NEW.closed_at, OLD.closed_at, now());
    END IF;
  ELSE
    NEW.closed_at := NULL;
  END IF;
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.tg_enqueue_contact_created()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  IF (to_jsonb(NEW) ->> 'is_demo') = 'true' THEN RETURN NEW; END IF; -- linha de demonstração não dispara efeito
  if new.import_id is not null then return new; end if;
  perform enqueue_automations(new.org_id, 'contact_created', to_jsonb(new));
  return new;
exception when others then raise warning 'tg_enqueue_contact_created falhou: %', sqlerrm; return new;
end; $function$;

CREATE OR REPLACE FUNCTION public.tg_enqueue_deal_stage_changed()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  IF (to_jsonb(NEW) ->> 'is_demo') = 'true' THEN RETURN NEW; END IF; -- linha de demonstração não dispara efeito
  if new.stage_id is not distinct from old.stage_id then return new; end if;
  perform enqueue_automations(new.org_id, 'deal_stage_changed', to_jsonb(new));
  return new;
exception when others then raise warning 'tg_enqueue_deal_stage_changed falhou: %', sqlerrm; return new;
end; $function$;

CREATE OR REPLACE FUNCTION public.tg_enqueue_message_received()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  IF (to_jsonb(NEW) ->> 'is_demo') = 'true' THEN RETURN NEW; END IF; -- linha de demonstração não dispara efeito
  if new.direction <> 'inbound' or new.is_internal_note = true or new.is_from_ai = true then return new; end if;
  perform enqueue_automations(new.org_id, 'message_received', to_jsonb(new));
  return new;
exception when others then raise warning 'tg_enqueue_message_received falhou: %', sqlerrm; return new;
end; $function$;

CREATE OR REPLACE FUNCTION public.tg_enqueue_tag_added()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_org uuid; v_demo boolean;
begin
  select c.org_id, c.is_demo into v_org, v_demo from contacts c where c.id = new.contact_id;
  if v_org is null or v_demo then return new; end if; -- linha de demonstração não dispara efeito
  perform enqueue_automations(v_org, 'tag_added', jsonb_build_object('contact_id', new.contact_id, 'tag_id', new.tag_id));
  return new;
exception when others then raise warning 'tg_enqueue_tag_added falhou: %', sqlerrm; return new;
end; $function$;

CREATE OR REPLACE FUNCTION public.tg_etapa_com_negocio()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF EXISTS (SELECT 1 FROM public.deals WHERE stage_id = OLD.id) THEN
    RAISE EXCEPTION 'A etapa "%" tem negócios. Mova os negócios para outra etapa antes de removê-la.', OLD.name
      USING ERRCODE = 'foreign_key_violation';
  END IF;
  RETURN OLD;
END; $function$;

CREATE OR REPLACE FUNCTION public.tg_import_concluida()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_rotulo TEXT := CASE NEW.kind WHEN 'contacts' THEN 'contatos' WHEN 'companies' THEN 'empresas' WHEN 'deals' THEN 'negócios' ELSE 'atividades' END;
  v_criados INT := COALESCE((NEW.stats->>'created')::int, 0);
  v_atualizados INT := COALESCE((NEW.stats->>'updated')::int, 0);
  v_erros INT := COALESCE((NEW.stats->>'error')::int, 0);
BEGIN
  IF NEW.status <> 'completed' OR OLD.status = 'completed' THEN RETURN NEW; END IF;
  IF NEW.created_by IS NULL THEN RETURN NEW; END IF;
  PERFORM create_notification(NEW.org_id, NEW.created_by, 'importacao_concluida',
    'Importação concluída: ' || v_criados || ' ' || v_rotulo || ' novos',
    v_atualizados || ' atualizados, ' || v_erros || ' com erro.', 'import', NEW.id);
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'tg_import_concluida falhou: %', SQLERRM;
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.tg_knowledge_documents_status()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN NEW.is_active := (NEW.status = 'approved'); NEW.updated_at := now(); RETURN NEW; END; $function$;

CREATE OR REPLACE FUNCTION public.tg_log_deal_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_cfg JSONB;
  v_origem TEXT;
  v_motivo TEXT;
  v_de TEXT;
  v_para TEXT;
  v_titulo TEXT;
  v_corpo TEXT;
  v_quem TEXT;
  v_user UUID;
BEGIN
  SELECT history_settings INTO v_cfg FROM public.organizations WHERE id = NEW.org_id;
  v_cfg := COALESCE(v_cfg, '{}'::jsonb);

  v_user := auth.uid();
  v_origem := NULLIF(current_setting('app.deal_origem', true), '');
  IF v_origem IS NULL THEN
    v_origem := CASE WHEN v_user IS NULL THEN 'automacao' ELSE 'usuario' END;
  END IF;
  IF v_origem NOT IN ('usuario', 'ia', 'automacao') THEN
    v_origem := 'automacao';
  END IF;
  IF COALESCE((v_cfg -> 'origins' ->> v_origem)::boolean, true) = false THEN
    RETURN NEW;
  END IF;

  v_motivo := NULLIF(current_setting('app.deal_motivo', true), '');
  v_quem := CASE v_origem
    WHEN 'ia' THEN 'pela IA'
    WHEN 'automacao' THEN 'por automação'
    ELSE COALESCE((SELECT 'por ' || full_name FROM public.profiles WHERE id = v_user), 'pela equipe')
  END;

  IF NEW.stage_id IS DISTINCT FROM OLD.stage_id
     AND COALESCE((v_cfg ->> 'stage_changes')::boolean, true) THEN
    SELECT name INTO v_de FROM public.pipeline_stages WHERE id = OLD.stage_id;
    SELECT name INTO v_para FROM public.pipeline_stages WHERE id = NEW.stage_id;
    v_titulo := 'Movido para ' || COALESCE(v_para, 'sem etapa');
    v_corpo := 'De ' || COALESCE(v_de, 'sem etapa') || ' para ' || COALESCE(v_para, 'sem etapa') || ', ' || v_quem
      || CASE WHEN v_motivo IS NULL THEN '.' ELSE '. Motivo: ' || v_motivo END;
    INSERT INTO public.activities (org_id, type, title, body, contact_id, deal_id, company_id, user_id, is_demo)
    VALUES (NEW.org_id, 'stage_change', v_titulo, v_corpo, NEW.contact_id, NEW.id, NEW.company_id, v_user, COALESCE(NEW.is_demo, false));
  END IF;

  IF NEW.status IS DISTINCT FROM OLD.status
     AND COALESCE((v_cfg ->> 'status_changes')::boolean, true) THEN
    v_titulo := CASE NEW.status::text
      WHEN 'won' THEN 'Negócio ganho'
      WHEN 'lost' THEN 'Negócio perdido'
      ELSE 'Negócio reaberto'
    END;
    v_corpo := v_titulo || ' ' || v_quem
      || CASE WHEN v_motivo IS NULL THEN '.' ELSE '. Motivo: ' || v_motivo END;
    INSERT INTO public.activities (org_id, type, title, body, contact_id, deal_id, company_id, user_id, is_demo)
    VALUES (NEW.org_id, 'stage_change', v_titulo, v_corpo, NEW.contact_id, NEW.id, NEW.company_id, v_user, COALESCE(NEW.is_demo, false));
  END IF;

  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'tg_log_deal_change falhou: %', SQLERRM;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.tg_notify_contact_assigned()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF (to_jsonb(NEW) ->> 'is_demo') = 'true' THEN RETURN NEW; END IF; -- linha de demonstração não dispara efeito
  IF public.mudanca_de_importacao(TG_OP, NEW.import_id, CASE WHEN TG_OP = 'UPDATE' THEN OLD.import_id END) THEN RETURN NEW; END IF;
  IF NEW.owner_id IS NULL OR NEW.owner_id IS NOT DISTINCT FROM OLD.owner_id THEN RETURN NEW; END IF;
  IF auth.uid() = NEW.owner_id THEN RETURN NEW; END IF;
  PERFORM create_notification(NEW.org_id, NEW.owner_id, 'lead_atribuido', 'Lead atribuído a você',
    trim(COALESCE(NEW.first_name, '') || ' ' || COALESCE(NEW.last_name, '')) || ' agora é seu contato.', 'contact', NEW.id);
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'tg_notify_contact_assigned falhou: %', SQLERRM;
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.tg_notify_conversation_assigned()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF (to_jsonb(NEW) ->> 'is_demo') = 'true' THEN RETURN NEW; END IF; -- linha de demonstração não dispara efeito
  IF NEW.assigned_to IS NULL OR NEW.assigned_to IS NOT DISTINCT FROM OLD.assigned_to THEN RETURN NEW; END IF;
  IF auth.uid() = NEW.assigned_to THEN RETURN NEW; END IF;
  PERFORM create_notification(NEW.org_id, NEW.assigned_to, 'conversa_atribuida', 'Conversa atribuída a você',
    'A conversa com ' || COALESCE(NEW.channel_contact_name, NEW.phone_number, 'um contato') || ' agora é sua.', 'conversation', NEW.id);
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'tg_notify_conversation_assigned falhou: %', SQLERRM;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.tg_notify_deal_assigned()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF (to_jsonb(NEW) ->> 'is_demo') = 'true' THEN RETURN NEW; END IF; -- linha de demonstração não dispara efeito
  IF public.mudanca_de_importacao(TG_OP, NEW.import_id, CASE WHEN TG_OP = 'UPDATE' THEN OLD.import_id END) THEN RETURN NEW; END IF;
  IF NEW.owner_id IS NULL OR NEW.owner_id IS NOT DISTINCT FROM OLD.owner_id THEN RETURN NEW; END IF;
  IF auth.uid() = NEW.owner_id THEN RETURN NEW; END IF;
  PERFORM create_notification(NEW.org_id, NEW.owner_id, 'negocio_atribuido', 'Negócio atribuído a você',
    'O negócio "' || NEW.title || '" agora é seu.', 'deal', NEW.id);
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'tg_notify_deal_assigned falhou: %', SQLERRM;
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.tg_notify_deal_status()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_type text; v_title text;
begin
  IF (to_jsonb(NEW) ->> 'is_demo') = 'true' THEN RETURN NEW; END IF; -- linha de demonstração não dispara efeito
  if new.status is not distinct from old.status then return new; end if;
  if new.status not in ('won', 'lost') then return new; end if;
  if new.status = 'won' then v_type := 'deal_ganho'; v_title := 'Negócio ganho: ' || new.title;
  else v_type := 'deal_perdido'; v_title := 'Negócio perdido: ' || new.title; end if;
  if new.owner_id is not null then
    perform create_notification(new.org_id, new.owner_id, v_type, v_title, null, 'deal', new.id);
  else
    perform notify_org_admins(new.org_id, v_type, v_title, null, 'deal', new.id);
  end if;
  return new;
exception when others then raise warning 'tg_notify_deal_status falhou: %', sqlerrm; return new;
end; $function$;

CREATE OR REPLACE FUNCTION public.tg_notify_human_takeover()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare r record; v_body text; v_notified boolean := false;
begin
  IF (to_jsonb(NEW) ->> 'is_demo') = 'true' THEN RETURN NEW; END IF; -- linha de demonstração não dispara efeito
  if new.status is not distinct from old.status then return new; end if;
  if new.status <> 'human_takeover' then return new; end if;
  v_body := 'A IA transferiu a conversa ' || coalesce(new.phone_number, '') || ' para atendimento humano.';
  if new.assigned_to is not null then
    perform create_notification(new.org_id, new.assigned_to, 'ia_acionou_humano', 'Atendimento humano solicitado', v_body, 'whatsapp_conversation', new.id);
    return new;
  end if;
  if new.team_id is not null then
    for r in select tm.user_id from team_members tm join profiles p on p.id = tm.user_id
             where tm.team_id = new.team_id and p.is_active loop
      perform create_notification(new.org_id, r.user_id, 'ia_acionou_humano', 'Atendimento humano solicitado', v_body, 'whatsapp_conversation', new.id);
      v_notified := true;
    end loop;
    if v_notified then return new; end if;
  end if;
  perform notify_org_admins(new.org_id, 'ia_acionou_humano', 'Atendimento humano solicitado', v_body, 'whatsapp_conversation', new.id);
  return new;
exception when others then raise warning 'tg_notify_human_takeover falhou: %', sqlerrm; return new;
end; $function$;

CREATE OR REPLACE FUNCTION public.tg_notify_new_lead()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_name text;
begin
  IF (to_jsonb(NEW) ->> 'is_demo') = 'true' THEN RETURN NEW; END IF; -- linha de demonstração não dispara efeito
  if new.import_id is not null then return new; end if;
  if not (coalesce(new.source, '') = 'capture_form' or new.status = 'lead') then return new; end if;
  v_name := trim(coalesce(new.first_name, '') || ' ' || coalesce(new.last_name, ''));
  if v_name = '' then v_name := coalesce(new.email, 'sem nome'); end if;
  if new.owner_id is not null then
    perform create_notification(new.org_id, new.owner_id, 'novo_lead', 'Novo lead: ' || v_name, null, 'contact', new.id);
  else
    perform notify_org_admins(new.org_id, 'novo_lead', 'Novo lead: ' || v_name, null, 'contact', new.id);
  end if;
  return new;
exception when others then raise warning 'tg_notify_new_lead falhou: %', sqlerrm; return new;
end; $function$;

CREATE OR REPLACE FUNCTION public.tg_notify_task_assigned()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  IF (to_jsonb(NEW) ->> 'is_demo') = 'true' THEN RETURN NEW; END IF; -- linha de demonstração não dispara efeito
  if public.mudanca_de_importacao(tg_op, new.import_id, case when tg_op = 'UPDATE' then old.import_id end) then return new; end if;
  if new.type <> 'task' or new.user_id is null then return new; end if;
  if tg_op = 'UPDATE' and new.user_id is not distinct from old.user_id then return new; end if;
  perform create_notification(new.org_id, new.user_id, 'tarefa_atribuida', 'Tarefa atribuída: ' || new.title, null, 'activity', new.id);
  return new;
exception when others then raise warning 'tg_notify_task_assigned falhou: %', sqlerrm; return new;
end; $function$;

CREATE OR REPLACE FUNCTION public.tg_sales_goal_periodo()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.period_start IS NULL THEN
    NEW.period_start := make_date(NEW.period_year, NEW.period_month, 1);
    NEW.period_end := (NEW.period_start + interval '1 month' - interval '1 day')::date;
  END IF;
  NEW.period_month := extract(month FROM NEW.period_start)::int;
  NEW.period_year := extract(year FROM NEW.period_start)::int;
  RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.url_do_projeto()
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
BEGIN
  PERFORM public.exigir_chamada_do_servidor(true);
  RETURN (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'project_url' LIMIT 1);
END;
$function$;

CREATE OR REPLACE FUNCTION public.user_belongs_to_org(_org_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _org_id IS NOT NULL AND _org_id = public.current_org_id();
$function$;

CREATE OR REPLACE FUNCTION public.vault_gravar_por_nome(p_name text, p_value text, p_description text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'vault'
AS $function$
DECLARE v_id uuid;
BEGIN
  IF p_value IS NULL OR btrim(p_value) = '' THEN RETURN; END IF;
  SELECT id INTO v_id FROM vault.secrets WHERE name = p_name;
  IF v_id IS NULL THEN PERFORM vault.create_secret(p_value, p_name, p_description);
  ELSE PERFORM vault.update_secret(v_id, p_value, p_name, p_description); END IF;
END; $function$;

CREATE OR REPLACE FUNCTION public.vault_update_secret(secret_id uuid, new_secret text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  PERFORM public.exigir_chamada_do_servidor();
  PERFORM vault.update_secret(secret_id, new_secret);
END;
$function$;

CREATE OR REPLACE FUNCTION public.ve_contato(p_contato uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ SELECT p_contato IS NOT NULL AND EXISTS (SELECT 1 FROM contacts WHERE id = p_contato AND owner_id = auth.uid()); $function$;

CREATE OR REPLACE FUNCTION public.ve_contato_do_time(p_contato uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT p_contato IS NOT NULL
     AND EXISTS (SELECT 1 FROM contacts WHERE id = p_contato AND (owner_id IS NULL OR public.do_meu_time(owner_id)));
$function$;

CREATE OR REPLACE FUNCTION public.ve_conversa(p_conversa uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ SELECT p_conversa IS NOT NULL AND EXISTS (SELECT 1 FROM conversations c WHERE c.id = p_conversa AND (c.assigned_to = auth.uid() OR public.ve_contato(c.contact_id))); $function$;

CREATE OR REPLACE FUNCTION public.ve_conversa_do_time(p_conversa uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT p_conversa IS NOT NULL
     AND EXISTS (
       SELECT 1 FROM conversations c
        WHERE c.id = p_conversa
          AND CASE WHEN c.assigned_to IS NOT NULL
                   THEN public.do_meu_time(c.assigned_to) OR public.ve_contato_do_time(c.contact_id)
                   ELSE c.contact_id IS NULL OR public.ve_contato_do_time(c.contact_id) END
     );
$function$;

CREATE OR REPLACE FUNCTION public.ve_negocio(p_negocio uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ SELECT p_negocio IS NOT NULL AND EXISTS (SELECT 1 FROM deals d WHERE d.id = p_negocio AND (d.owner_id = auth.uid() OR public.ve_contato(d.contact_id))); $function$;

CREATE OR REPLACE FUNCTION public.ve_negocio_do_time(p_negocio uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT p_negocio IS NOT NULL
     AND EXISTS (
       SELECT 1 FROM deals d
        WHERE d.id = p_negocio
          AND CASE WHEN d.owner_id IS NOT NULL
                   THEN public.do_meu_time(d.owner_id) OR public.ve_contato_do_time(d.contact_id)
                   ELSE d.contact_id IS NULL OR public.ve_contato_do_time(d.contact_id) END
     );
$function$;

CREATE OR REPLACE FUNCTION public.webhook_contato_json(p_contact uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT jsonb_strip_nulls(jsonb_build_object(
    'id', c.id, 'first_name', c.first_name, 'last_name', c.last_name,
    'name', trim(concat(c.first_name, ' ', coalesce(c.last_name, ''))),
    'email', c.email, 'phone', c.phone, 'whatsapp', c.whatsapp_phone, 'status', c.status,
    'source', c.source, 'lead_score', c.lead_score,
    'company', CASE WHEN co.id IS NULL THEN NULL ELSE jsonb_build_object('id', co.id, 'name', co.name) END,
    'custom_fields', c.custom_fields, 'created_at', c.created_at))
  FROM contacts c LEFT JOIN companies co ON co.id = c.company_id
  WHERE c.id = p_contact
    AND (public.chamada_do_servidor()
         OR (public.user_belongs_to_org(c.org_id) AND (NOT public.carteira_restrita() OR c.owner_id = auth.uid())));
$function$;

CREATE OR REPLACE FUNCTION public.webhook_negocio_json(p_deal uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT jsonb_strip_nulls(jsonb_build_object(
    'id', d.id,
    'title', d.title,
    'value', d.value,
    'currency', d.currency,
    'status', d.status,
    'probability', d.probability,
    'close_date', d.close_date,
    'stage', CASE WHEN s.id IS NULL THEN NULL
                  ELSE jsonb_strip_nulls(jsonb_build_object('id', s.id, 'name', s.name, 'win_probability', s.win_probability)) END,
    'pipeline', CASE WHEN pl.id IS NULL THEN NULL
                     ELSE jsonb_build_object('id', pl.id, 'name', pl.name) END,
    'owner', CASE WHEN p.id IS NULL THEN NULL
                  ELSE jsonb_strip_nulls(jsonb_build_object('id', p.id, 'name', p.full_name, 'email', p.email)) END,
    'loss_reason', lr.label,
    'custom_fields', d.custom_fields,
    'created_at', d.created_at,
    'updated_at', d.updated_at
  ))
  FROM deals d
  LEFT JOIN pipeline_stages s ON s.id = d.stage_id
  LEFT JOIN pipelines pl ON pl.id = s.pipeline_id
  LEFT JOIN profiles p ON p.id = d.owner_id
  LEFT JOIN loss_reasons lr ON lr.id = d.loss_reason_id
  WHERE d.id = p_deal
    AND (public.chamada_do_servidor()
         OR (public.user_belongs_to_org(d.org_id)
             AND (NOT public.carteira_restrita() OR d.owner_id = auth.uid() OR public.ve_contato(d.contact_id))));
$function$;

CREATE OR REPLACE FUNCTION public.webhook_on_activity()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF coalesce(NEW.is_demo, false) THEN
    RETURN NEW;
  END IF;
  PERFORM enqueue_webhook_event(NEW.org_id, 'activity.created', jsonb_strip_nulls(jsonb_build_object(
    'activity', jsonb_strip_nulls(jsonb_build_object(
      'id', NEW.id, 'type', NEW.type, 'title', NEW.title, 'body', NEW.body,
      'due_date', NEW.due_date, 'deal_id', NEW.deal_id, 'created_at', NEW.created_at)),
    'contact', CASE WHEN NEW.contact_id IS NULL THEN NULL ELSE webhook_contato_json(NEW.contact_id) END)));
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.webhook_on_contact()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF coalesce(NEW.is_demo, false) OR NEW.merged_into_id IS NOT NULL THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'UPDATE'
     AND NEW.first_name IS NOT DISTINCT FROM OLD.first_name
     AND NEW.last_name IS NOT DISTINCT FROM OLD.last_name
     AND NEW.email IS NOT DISTINCT FROM OLD.email
     AND NEW.phone IS NOT DISTINCT FROM OLD.phone
     AND NEW.whatsapp_phone IS NOT DISTINCT FROM OLD.whatsapp_phone
     AND NEW.company_id IS NOT DISTINCT FROM OLD.company_id
     AND NEW.status IS NOT DISTINCT FROM OLD.status
     AND NEW.custom_fields IS NOT DISTINCT FROM OLD.custom_fields THEN
    RETURN NEW;
  END IF;
  PERFORM enqueue_webhook_event(NEW.org_id,
    CASE WHEN TG_OP = 'INSERT' THEN 'contact.created' ELSE 'contact.updated' END,
    jsonb_build_object('contact', webhook_contato_json(NEW.id)));
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.webhook_on_conversation()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_evento TEXT;
BEGIN
  IF coalesce(NEW.is_demo, false) THEN RETURN NEW; END IF;
  IF TG_OP = 'INSERT' THEN v_evento := 'conversation.started';
  ELSIF NEW.status = 'human_takeover' AND OLD.status IS DISTINCT FROM 'human_takeover' THEN v_evento := 'conversation.handoff';
  ELSE RETURN NEW; END IF;
  PERFORM enqueue_webhook_event(NEW.org_id, v_evento, jsonb_strip_nulls(jsonb_build_object(
    'conversation', jsonb_build_object('id', NEW.id, 'channel', coalesce(NEW.channel, 'whatsapp'), 'provider', NEW.provider, 'phone', NEW.phone_number, 'status', NEW.status, 'assigned_to', NEW.assigned_to, 'deal_id', NEW.deal_id),
    'contact', CASE WHEN NEW.contact_id IS NULL THEN NULL ELSE webhook_contato_json(NEW.contact_id) END
  )));
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.webhook_on_deal()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_data jsonb;
BEGIN
  IF coalesce(NEW.is_demo, false) THEN
    RETURN NEW;
  END IF;
  v_data := jsonb_strip_nulls(jsonb_build_object(
    'deal', webhook_negocio_json(NEW.id),
    'contact', CASE WHEN NEW.contact_id IS NULL THEN NULL ELSE webhook_contato_json(NEW.contact_id) END));
  IF TG_OP = 'INSERT' THEN
    PERFORM enqueue_webhook_event(NEW.org_id, 'deal.created', v_data);
    RETURN NEW;
  END IF;
  IF NEW.stage_id IS DISTINCT FROM OLD.stage_id THEN
    PERFORM enqueue_webhook_event(NEW.org_id, 'deal.stage_changed',
      v_data || jsonb_build_object('previous_stage',
        (SELECT jsonb_build_object('id', s.id, 'name', s.name) FROM pipeline_stages s WHERE s.id = OLD.stage_id)));
  END IF;
  IF NEW.status IS DISTINCT FROM OLD.status AND NEW.status IN ('won', 'lost') THEN
    PERFORM enqueue_webhook_event(NEW.org_id, CASE WHEN NEW.status = 'won' THEN 'deal.won' ELSE 'deal.lost' END, v_data);
  END IF;
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.webhook_on_deal_assigned()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF coalesce(NEW.is_demo, false) OR NEW.owner_id IS NULL OR NEW.owner_id IS NOT DISTINCT FROM OLD.owner_id THEN RETURN NEW; END IF;
  PERFORM enqueue_webhook_event(NEW.org_id, 'deal.assigned', jsonb_strip_nulls(jsonb_build_object(
    'deal', webhook_negocio_json(NEW.id),
    'owner', (SELECT jsonb_build_object('id', p.id, 'name', p.full_name, 'email', p.email) FROM profiles p WHERE p.id = NEW.owner_id),
    'contact', CASE WHEN NEW.contact_id IS NULL THEN NULL ELSE webhook_contato_json(NEW.contact_id) END
  )));
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.webhook_on_message()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_conv record; v_evento TEXT;
BEGIN
  IF coalesce(NEW.is_demo, false) OR coalesce(NEW.is_internal_note, false) THEN RETURN NEW; END IF;
  v_evento := CASE WHEN NEW.direction = 'inbound' THEN 'message.received' ELSE 'message.sent' END;
  SELECT id, contact_id, channel, provider, phone_number INTO v_conv FROM conversations WHERE id = NEW.conversation_id;
  PERFORM enqueue_webhook_event(NEW.org_id, v_evento, jsonb_strip_nulls(jsonb_build_object(
    'message', jsonb_strip_nulls(jsonb_build_object('id', NEW.id, 'type', NEW.type, 'content', NEW.content, 'media_url', NEW.media_url, 'is_from_ai', NEW.is_from_ai, 'created_at', NEW.created_at)),
    'conversation', jsonb_build_object('id', v_conv.id, 'channel', coalesce(v_conv.channel, 'whatsapp'), 'provider', v_conv.provider, 'phone', v_conv.phone_number),
    'contact', CASE WHEN v_conv.contact_id IS NULL THEN NULL ELSE webhook_contato_json(v_conv.contact_id) END
  )));
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.webhook_on_nps()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF coalesce(NEW.is_demo, false) OR NEW.score IS NULL
     OR (TG_OP = 'UPDATE' AND OLD.score IS NOT DISTINCT FROM NEW.score) THEN
    RETURN NEW;
  END IF;
  PERFORM enqueue_webhook_event(NEW.org_id, 'nps.submitted', jsonb_strip_nulls(jsonb_build_object(
    'nps', jsonb_strip_nulls(jsonb_build_object(
      'id', NEW.id, 'score', NEW.score, 'comment', NEW.comment, 'channel', NEW.channel,
      'category', CASE WHEN NEW.score >= 9 THEN 'promoter' WHEN NEW.score >= 7 THEN 'passive' ELSE 'detractor' END,
      'responded_at', NEW.responded_at)),
    'contact', CASE WHEN NEW.contact_id IS NULL THEN NULL ELSE webhook_contato_json(NEW.contact_id) END)));
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RETURN NEW;
END;
$function$;
