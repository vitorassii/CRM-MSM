// Regras puras da campanha de WhatsApp (revisão de lançamento, P2-9).

/** Mais que o teto de execução de uma function: depois disso ninguém está enviando. */
export const CAMPANHA_TRAVADA_MS = 10 * 60 * 1000;

export interface EstadoDaCampanha {
  status: string;
  is_demo?: boolean | null;
  scheduled_at?: string | null;
  started_at?: string | null;
}

/** Agendada e com a hora vencida: é a vez dela sair pelo cron. */
export function agendadaVencida(c: EstadoDaCampanha, agora: Date): boolean {
  if (c.status !== "scheduled" || !c.scheduled_at) return false;
  const quando = new Date(c.scheduled_at).getTime();
  return Number.isFinite(quando) && quando <= agora.getTime();
}

/**
 * Por que a campanha não pode sair agora (null = pode). Uma execução que
 * estourou o tempo da function deixa a campanha em "sending" para sempre;
 * passado o prazo, retomar é seguro: só os destinatários "pending" saem.
 */
export function motivoParaNaoEnviar(c: EstadoDaCampanha, agora: Date): string | null {
  if (c.is_demo) return "Campanha de demonstração não é enviada.";
  if (c.status === "completed") return "Campanha já concluída.";
  if (c.status === "cancelled") return "Campanha cancelada.";
  const iniciou = c.started_at ? new Date(c.started_at).getTime() : 0;
  if (c.status === "sending" && agora.getTime() - iniciou < CAMPANHA_TRAVADA_MS) return "Campanha já está em envio.";
  return null;
}
