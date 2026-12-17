-- 0005: views

CREATE OR REPLACE VIEW public.agent_conversation_load WITH (security_invoker=true) AS
 SELECT org_id,
    assigned_to AS agent_id,
    channel,
    count(*) AS active_conversations,
    COALESCE(sum(unread_count), 0::bigint) AS total_unread
   FROM public.conversations c
  WHERE (status = ANY (ARRAY['ai_active'::public.conversation_status, 'human_takeover'::public.conversation_status])) AND assigned_to IS NOT NULL
  GROUP BY org_id, assigned_to, channel;

CREATE OR REPLACE VIEW public.products_with_metrics WITH (security_invoker=on) AS
 SELECT p.id,
    p.org_id,
    p.name,
    p.description,
    p.price,
    p.currency,
    p.is_active,
    p.custom_fields,
    p.created_at,
    p.updated_at,
    p.is_demo,
    p.stock_quantity,
    p.stock_minimum_alert,
    p.track_stock,
    count(dp.id) FILTER (WHERE d.status = 'open'::public.deal_status) AS deals_in_progress,
    count(dp.id) FILTER (WHERE d.status = 'won'::public.deal_status) AS deals_won,
    sum(dp.total_price) FILTER (WHERE d.status = 'won'::public.deal_status) AS total_revenue
   FROM public.products p
     LEFT JOIN public.deal_products dp ON dp.product_id = p.id
     LEFT JOIN public.deals d ON d.id = dp.deal_id
  GROUP BY p.id;
