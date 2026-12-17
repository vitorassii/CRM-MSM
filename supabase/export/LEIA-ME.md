# Exportação do banco — LEIA-ME

Gerado em 2026-12-17 a partir do catálogo do banco (não é pg_dump). Os 11 arquivos .sql devem rodar na ordem
do nome. Foram executados do zero num PostgreSQL 17 vazio, sem erro, e o resultado foi comparado com o banco
de origem: 5.634 itens idênticos (1.270 colunas, 507 constraints, 294 índices, 137 funções, 69 triggers,
225 políticas, RLS de 110 tabelas, 2 views, permissões de tabela/coluna/função e os 16 modelos da biblioteca).
O teste local usou substitutos simples para auth, storage, vault, pg_net e pg_cron; num Supabase real esses
esquemas já existem.

## Arquivos
| Arquivo | Conteúdo |
|---|---|
| 20261217000100_extensoes_e_tipos.sql | extensões e 8 enums |
| 20261217000200_tabelas.sql | 110 tabelas (colunas, tipos, NOT NULL, colunas geradas) |
| 20261217000300_funcoes.sql | 137 funções (trigger e SECURITY DEFINER inclusive) |
| 20261217000400_defaults_constraints_indices.sql | defaults, 110 PKs, 40 unique, 2 exclusion, 113 checks, 242 FKs, índices, replica identity, comentários |
| 20261217000500_views.sql | 2 views (security_invoker) |
| 20261217000600_triggers.sql | 69 triggers (68 em public + on_auth_user_created em auth.users) |
| 20261217000700_rls_politicas.sql | RLS ligado nas 110 tabelas + 216 políticas |
| 20261217000800_permissoes.sql | GRANT/REVOKE de tabelas, colunas e funções |
| 20261217000900_storage_e_realtime.sql | 4 buckets, 9 políticas de storage.objects, 7 tabelas no realtime |
| 20261217001000_dados_de_configuracao.sql | project_config (1 linha) e library_templates (16 modelos) |
| 20261217001100_pos_instalacao.sql | passos manuais: cron, Vault, URL do app (tudo comentado) |

## 3. Segredos e variáveis de ambiente das edge functions (só nomes)
| Nome | Usado por |
|---|---|
| SUPABASE_URL | todas as 79 functions (injetado pelo Supabase) |
| SUPABASE_SERVICE_ROLE_KEY | todas as 79 functions (injetado pelo Supabase) |
| SUPABASE_ANON_KEY | assistente, enviar-para-disparo, meeting-briefing, meeting-coach, meeting-livekit-webhook, meeting-recording, meeting-token, meeting-transcribe, meeting-wrapup (injetado pelo Supabase) |
| LOVABLE_API_KEY | via _shared/ai.ts: ai-outreach, ai-reply, analyze-conversation, appointment-dispatcher, assistente, calendar, diagnose-ai-error, generate-starter-kit, generate-system-prompt, improve-text, meeting-briefing, meeting-coach, meeting-wrapup, predict-deal-close, voice, voice-call-finalize, voice-campaign-dispatcher, voice-webhook |
| ANTHROPIC_API_KEY | as mesmas 18 functions de IA acima (via _shared/ai.ts) |
| AI_GATEWAY_MODEL, AI_ANTHROPIC_MODEL, AI_OPENAI_MODEL, AI_GEMINI_MODEL | opcionais, as mesmas 18 functions de IA (troca o modelo padrão) |
| ELEVENLABS_API_KEY | via _shared/audio.ts: ai-reply, demo-data, elevenlabs-voices, evolution-webhook, meta-webhook, zernio-webhook |
| GOOGLE_CLIENT_ID, GOOGLE_CLIENT_SECRET | via _shared/google.ts (reserva; o Vault vem antes): appointment-dispatcher, automation-dispatcher, email-settings, gmail-auth-url, gmail-oauth-callback, gmail-sync, notification-dispatcher, send-email, sequence-dispatcher |
| APP_URL | check-user-active, ensure-auth-trigger, gmail-oauth-callback, registrar-app-url (opcional) |
| AI_DEBOUNCE_MS | evolution-webhook (opcional, padrão 8000) |
| LOVABLE_CRON_SECRET, LOVABLE_CRON_SECRET_PREVIOUS | só em _shared/cron-auth.ts, que nenhuma function importa |

Segredos configurados hoje neste projeto: LOVABLE_API_KEY e LOVABLE_CRON_SECRET (os dois são da Lovable e não existem fora dela).

Segredos guardados no Vault do banco (não são variáveis de ambiente e não vão no SQL):
project_url, internal_cron_secret, app_url, google_client_id, google_client_secret, e por registro:
evolution_api_key:<id>, meta_access_token:<id>, meta_app_secret:<id>, zernio_api_key:<id>,
zernio_webhook_secret:<id>, gmail_access_token:<id>, gmail_refresh_token:<id>, além das chaves gravadas por
store-api-key, crm-connect e crm-oauth-callback (create_secret).

## 5. Edge functions (79)
aceitar-convite, ai-outreach, ai-reply, analyze-conversation, api, appointment-dispatcher, assistente, automation-dispatcher, bootstrap-profile, calcom-webhook, calendar, calendar-oauth-callback, campaign-dispatcher, capture-form-embed, check-user-active, confirmar-primeiro-acesso, crm-connect, crm-oauth-callback, delete-api-key, demo-data, diagnose-ai-error, elevenlabs-voices, email-settings, ensure-auth-trigger, enviar-para-disparo, enviar-proposta, erp-outbound, erp-webhook, evolution-connect, evolution-list-instances, evolution-send-message, evolution-sync-status, evolution-webhook, followup-dispatcher, generate-starter-kit, generate-system-prompt, gmail-auth-url, gmail-oauth-callback, gmail-sync, import-run, improve-text, integration-sandbox, meeting-briefing, meeting-coach, meeting-livekit-webhook, meeting-recording, meeting-token, meeting-transcribe, meeting-wrapup, message-templates, meta-send-message, meta-verify, meta-webhook, notification-dispatcher, nps-dispatcher, predict-deal-close, registrar-app-url, save-channel-credentials, scheduled-message-dispatcher, send-email, send-template-message, sequence-dispatcher, store-api-key, subido-feed, submit-capture-form, validate-api-key, validate-signup, voice, voice-call-finalize, voice-campaign-dispatcher, voice-webhook, webhook-dispatcher, webhook-inbound, zernio-connect-channel, zernio-list-accounts, zernio-register-webhook, zernio-send-message, zernio-sync-status, zernio-webhook

supabase/config.toml só declara `verify_jwt = false` para subido-feed.
Teste feito: GET sem Authorization em cada uma das 79. Nenhuma foi barrada antes de chegar ao código;
todas responderam pelo próprio código. Ou seja, neste ambiente todas rodam, na prática, sem verify_jwt.
