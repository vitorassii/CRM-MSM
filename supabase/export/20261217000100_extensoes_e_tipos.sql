-- 0001: extensões, enums e sequences
SET check_function_bodies = false;

CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA public;
CREATE EXTENSION IF NOT EXISTS pg_cron;  -- esquema gerenciado: pg_catalog
CREATE EXTENSION IF NOT EXISTS pg_net WITH SCHEMA public;
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;  -- esquema gerenciado: extensions
CREATE EXTENSION IF NOT EXISTS pg_trgm WITH SCHEMA public;
CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS supabase_vault;  -- esquema gerenciado: vault
CREATE EXTENSION IF NOT EXISTS "uuid-ossp" WITH SCHEMA extensions;

CREATE TYPE public.activity_type AS ENUM ('call', 'email', 'meeting', 'note', 'task', 'stage_change');
CREATE TYPE public.app_role AS ENUM ('admin', 'member');
CREATE TYPE public.contact_status AS ENUM ('lead', 'prospect', 'customer', 'churned');
CREATE TYPE public.conversation_status AS ENUM ('ai_active', 'human_takeover', 'closed');
CREATE TYPE public.crm_role AS ENUM ('diretor', 'gerente', 'agente');
CREATE TYPE public.deal_status AS ENUM ('open', 'won', 'lost');
CREATE TYPE public.distribution_mode AS ENUM ('open_queue', 'round_robin', 'ai_directed');
CREATE TYPE public.messaging_provider AS ENUM ('evolution', 'meta_official', 'zernio');
