// Dispara uma campanha de WhatsApp pelos provedores oficiais: Meta e Zernio.
//
// Carrega os destinatários pendentes, personaliza a mensagem por contato e envia,
// atualizando o status de cada destinatário e o contador da campanha.
//
// Quem chama (revisão de lançamento, P2-9):
//  - o administrador, pelo botão Disparar (campaign_id no corpo);
//  - o cron, a cada 5 min (x-cron-secret), para as campanhas "scheduled" com a
//    hora vencida. Antes a data de agendamento era gravada e ignorada.
//
// Regra de negócio do Sprint 7: campanhas valem para Meta Oficial e Zernio.
// A Evolution fica bloqueada: é API não oficial, sujeita a bloqueio por spam.
//
// Sobre templates: a Meta não permite mensagem livre para abrir conversa de negócio.
//  - Zernio: template é sempre obrigatório (a API recusa com TEMPLATE_REQUIRED).
//  - Meta: se a campanha tem template_name, envia como template; senão mantém o
//    envio de texto livre, que só entrega dentro da janela de 24h.
// Em ambos, os valores das variáveis saem dos placeholders {{...}} de
// message_template, na ordem em que aparecem, renderizados por contato.
import { createClient, type SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.45.0";
import { contasDaOrg, zernioAccountIdDaConta } from "../_shared/canal.ts";
import { agendadaVencida, CAMPANHA_TRAVADA_MS, motivoParaNaoEnviar } from "../_shared/campanha.ts";
import { chamadaInterna, cronAutorizado } from "../_shared/seguranca.ts";
import { usuarioAprovado } from "../_shared/usuario.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-cron-secret",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const GRAPH_VERSION = "v21.0";
const ZERNIO_API = "https://zernio.com/api/v1";
/** Campanhas vencidas por rodada do cron: cada uma pode levar minutos. */
const CAMPANHAS_POR_RODADA = 3;

const SELECAO = "id, org_id, message_template, status, channel, provider, template_name, template_language, started_at, scheduled_at, is_demo";

interface Campanha {
  id: string;
  org_id: string;
  message_template: string;
  status: string;
  channel: string | null;
  provider: string | null;
  template_name: string | null;
  template_language: string | null;
  started_at: string | null;
  scheduled_at: string | null;
  is_demo: boolean | null;
}

interface Resultado {
  status: number;
  body: Record<string, unknown>;
}

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function render(template: string, vars: Record<string, string>): string {
  return template.replace(/\{\{(\w+)\}\}/g, (_m, key) => vars[key] ?? "");
}

/** Valores das variáveis na ordem em que os placeholders aparecem no template. */
function orderedParams(template: string, vars: Record<string, string>): string[] {
  return [...template.matchAll(/\{\{(\w+)\}\}/g)].map((m) => vars[m[1]] ?? "");
}

/** Envia os destinatários pendentes de uma campanha. Mesmo caminho para o botão e para o cron. */
async function dispararCampanha(admin: SupabaseClient, campaign: Campanha): Promise<Resultado> {
  const motivo = motivoParaNaoEnviar(campaign, new Date());
  if (motivo) return { status: 409, body: { error: motivo } };

  const provider = campaign.provider ?? "meta_official";
  const channel = campaign.channel ?? "whatsapp";
  if (provider !== "meta_official" && provider !== "zernio") {
    return { status: 400, body: { error: "Campanhas em massa só são permitidas na API Oficial (Meta) ou no Zernio." } };
  }
  // A Graph API só entrega mensagem de negócio nesses três canais.
  if (provider === "meta_official" && !["whatsapp", "instagram", "facebook"].includes(channel)) {
    return { status: 400, body: { error: `A API Oficial (Meta) não entrega no canal ${channel}. Use o Zernio.` } };
  }

  // ---- Conta que envia, antes de marcar a campanha como "sending" ----
  // Campanha inicia conversa: só uma conta de papel "ativo" (ou "ambos") pode
  // disparar. Conta passiva nunca prospecta (ver _shared/canal.ts).
  let metaConfig: { phone_number_id: string; access_token: string } | null = null;
  let zernio: { apiKey: string; accountId: string } | null = null;

  const [conta] = await contasDaOrg(admin, campaign.org_id, {
    provider, channel: provider === "zernio" ? channel : "whatsapp", papel: "ativo",
  });
  if (!conta) {
    return {
      status: 400,
      body: {
        error: provider === "meta_official"
          ? "Nenhum número da API Oficial (Meta) com papel ativo para disparar campanhas."
          : `Nenhuma conta de ${channel} no Zernio com papel ativo para disparar campanhas.`,
      },
    };
  }

  if (provider === "meta_official") {
    if (!conta.meta) return { status: 400, body: { error: "Nenhuma instância Meta ativa" } };
    metaConfig = conta.meta;
  } else {
    if (!conta.zernio) return { status: 400, body: { error: "Zernio não configurado para esta organização." } };

    // Só o WhatsApp exige template: nos demais canais o Zernio abre a conversa
    // com texto livre.
    if (channel === "whatsapp" && (!campaign.template_name || !campaign.template_language)) {
      return {
        status: 400,
        body: {
          error: "Campanha de WhatsApp pelo Zernio exige um template aprovado: o WhatsApp "
            + "não permite mensagem livre para iniciar conversa.",
        },
      };
    }

    const accountId = await zernioAccountIdDaConta(conta, channel);
    if (!accountId) {
      return { status: 400, body: { error: `Nenhuma conta de ${channel} conectada no Zernio.` } };
    }
    zernio = { apiKey: conta.zernio.api_key, accountId };
  }

  // Reserva atômica: o UPDATE só vale se a campanha ainda estiver no estado
  // que foi lido. Cron e botão (ou duas rodadas do cron) podem ler a mesma
  // campanha; só um deles muda o status, o outro recebe 409 e não reenvia.
  const agoraISO = new Date().toISOString();
  let reserva = admin
    .from("campaigns")
    .update({ status: "sending", started_at: agoraISO, updated_at: agoraISO })
    .eq("id", campaign.id)
    .eq("status", campaign.status);
  if (campaign.status === "sending") {
    reserva = campaign.started_at ? reserva.eq("started_at", campaign.started_at) : reserva.is("started_at", null);
  }
  const { data: reservada, error: erroReserva } = await reserva.select("id");
  if (erroReserva) return { status: 500, body: { error: `Não deu para reservar a campanha: ${erroReserva.message}` } };
  if (!reservada?.length) return { status: 409, body: { error: "Campanha já está em envio." } };

  const { data: recipients } = await admin
    .from("campaign_recipients")
    .select("id, phone_number, channel_contact_id, contact:contacts(first_name, company:companies(name))")
    .eq("campaign_id", campaign.id)
    .eq("status", "pending");

  let sent = 0;
  let failed = 0;

  for (const recipient of recipients ?? []) {
    const contact = recipient.contact as { first_name?: string; company?: { name?: string } } | null;
    const vars = {
      nome: contact?.first_name ?? "",
      empresa: contact?.company?.name ?? "",
    };
    const text = render(campaign.message_template, vars);
    const params = orderedParams(campaign.message_template, vars);
    // WhatsApp continua endereçando por telefone; os demais canais usam o
    // identificador da plataforma gravado na criação da campanha.
    const destination = channel === "whatsapp"
      ? recipient.phone_number
      : (recipient.channel_contact_id ?? recipient.phone_number);

    let ok = false;
    let errorMsg: unknown = "Falha no envio";

    if (provider === "meta_official") {
      const body = campaign.template_name
        ? {
          messaging_product: "whatsapp",
          to: destination,
          type: "template",
          template: {
            name: campaign.template_name,
            language: { code: campaign.template_language ?? "pt_BR" },
            ...(params.length > 0
              ? {
                components: [{
                  type: "body",
                  parameters: params.map((v) => ({ type: "text", text: v })),
                }],
              }
              : {}),
          },
        }
        : {
          messaging_product: "whatsapp",
          to: destination,
          type: "text",
          text: { body: text },
        };

      const resp = await fetch(
        `https://graph.facebook.com/${GRAPH_VERSION}/${metaConfig!.phone_number_id}/messages`,
        {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Authorization: `Bearer ${metaConfig!.access_token}`,
          },
          body: JSON.stringify(body),
        },
      );
      ok = resp.ok;
      if (!ok) {
        const err = await resp.json().catch(() => ({}));
        errorMsg = err?.error?.error_user_msg ?? err?.error?.message ?? errorMsg;
      }
    } else {
      // Zernio: abre (ou reusa) a conversa. No WhatsApp isso exige template
      // aprovado; nos demais canais vai o texto renderizado.
      const zernioBody: Record<string, unknown> = {
        accountId: zernio!.accountId,
        participantId: destination,
      };
      if (channel === "whatsapp") {
        zernioBody.templateName = campaign.template_name;
        zernioBody.templateLanguage = campaign.template_language;
        if (params.length > 0) zernioBody.templateParams = params;
      } else {
        zernioBody.message = text;
      }

      const resp = await fetch(`${ZERNIO_API}/inbox/conversations`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${zernio!.apiKey}`,
        },
        body: JSON.stringify(zernioBody),
      });
      ok = resp.ok;
      if (!ok) {
        const err = await resp.json().catch(() => ({}));
        errorMsg = err?.error ?? errorMsg;
      }
    }

    if (ok) {
      await admin
        .from("campaign_recipients")
        .update({ status: "sent", sent_at: new Date().toISOString() })
        .eq("id", recipient.id);
      sent++;
    } else {
      const detail = typeof errorMsg === "string" ? errorMsg : JSON.stringify(errorMsg);
      await admin
        .from("campaign_recipients")
        .update({ status: "failed", error_msg: detail.slice(0, 500) })
        .eq("id", recipient.id);
      failed++;
    }
  }

  // Conta pelo banco, não pela execução: numa retomada, `sent` só tem a parte
  // enviada agora.
  const { count: totalEnviados } = await admin
    .from("campaign_recipients")
    .select("id", { count: "exact", head: true })
    .eq("campaign_id", campaign.id)
    .eq("status", "sent");

  await admin
    .from("campaigns")
    .update({
      status: "completed",
      completed_at: new Date().toISOString(),
      sent_count: totalEnviados ?? sent,
      updated_at: new Date().toISOString(),
    })
    .eq("id", campaign.id);

  return { status: 200, body: { ok: true, provider, sent, failed } };
}

/** Campanha agendada que não pode sair: pausa e avisa os administradores. */
async function pausarComMotivo(admin: SupabaseClient, campaign: Campanha, motivo: string) {
  const { error } = await admin
    .from("campaigns")
    .update({ status: "paused", updated_at: new Date().toISOString() })
    .eq("id", campaign.id)
    .eq("status", campaign.status);
  if (error) {
    console.error(`[campaign-dispatcher] pausar ${campaign.id}: ${error.message}`);
    return;
  }
  const { error: erroAviso } = await admin.rpc("notify_org_admins", {
    p_org: campaign.org_id,
    p_event_type: "campanha_pausada",
    p_title: "Campanha agendada não saiu",
    p_body: `${motivo} Corrija em Configurações > Campanhas e clique em Disparar.`,
    p_entity_type: "campaign",
    p_entity_id: campaign.id,
  });
  if (erroAviso) console.error(`[campaign-dispatcher] aviso da campanha ${campaign.id}: ${erroAviso.message}`);
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: corsHeaders });

  try {
    const admin = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );

    // ---- Cron: campanhas agendadas com a hora vencida, uma por vez; e as que
    // ficaram em "sending" por mais de 10 min (function que estourou o tempo),
    // que ninguém mais olha quando o envio é agendado ----
    if (chamadaInterna(req) || await cronAutorizado(req, admin)) {
      const agora = new Date();
      const limiteTravada = new Date(agora.getTime() - CAMPANHA_TRAVADA_MS).toISOString();
      const { data: vencidas, error } = await admin
        .from("campaigns")
        .select(SELECAO)
        .or(`and(status.eq.scheduled,scheduled_at.lte.${agora.toISOString()}),and(status.eq.sending,started_at.lt.${limiteTravada})`)
        .eq("is_demo", false)
        .order("scheduled_at", { nullsFirst: false })
        .limit(CAMPANHAS_POR_RODADA);
      if (error) return json({ error: `Não deu para listar as campanhas agendadas: ${error.message}` }, 500);

      const resultados: Record<string, unknown>[] = [];
      for (const c of (vencidas ?? []) as Campanha[]) {
        if (c.status === "scheduled" && !agendadaVencida(c, agora)) continue;
        try {
          const r = await dispararCampanha(admin, c);
          if (r.status === 400) {
            // Campanha que não passa na validação (sem conta ativa, sem template)
            // sairia da fila só com log e ocuparia uma vaga a cada 5 min para
            // sempre. Pausa, e o admin recebe o motivo para corrigir e disparar.
            await pausarComMotivo(admin, c, String(r.body.error));
          } else if (r.status !== 200) {
            console.error(`[campaign-dispatcher] campanha ${c.id}: ${String(r.body.error)}`);
          }
          resultados.push({ id: c.id, http: r.status, ...r.body });
        } catch (e) {
          // Uma campanha com erro de rede ou de banco não derruba a rodada.
          const msg = e instanceof Error ? e.message : String(e);
          console.error(`[campaign-dispatcher] campanha ${c.id} falhou: ${msg}`);
          resultados.push({ id: c.id, http: 500, error: msg });
        }
      }
      return json({ ok: true, processadas: resultados.length, resultados });
    }

    // ---- Botão Disparar: administrador aprovado da organização da campanha ----
    const acesso = await usuarioAprovado(req, admin, { exigirAdmin: true });
    if (!acesso.ok) return json({ error: acesso.erro }, acesso.status);

    const { campaign_id } = await req.json().catch(() => ({}));
    if (!campaign_id) return json({ error: "Informe campaign_id." }, 400);

    const { data: campaign } = await admin
      .from("campaigns")
      .select(SELECAO)
      .eq("id", campaign_id)
      .maybeSingle();
    if (!campaign) return json({ error: "Campanha não encontrada" }, 404);
    if ((campaign as Campanha).org_id !== acesso.orgId) return json({ error: "Sem acesso a esta campanha" }, 403);

    const r = await dispararCampanha(admin, campaign as Campanha);
    return json(r.body, r.status);
  } catch (err) {
    return json({ error: err instanceof Error ? err.message : "Erro inesperado" }, 500);
  }
});
