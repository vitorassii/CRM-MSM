import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { agendadaVencida, motivoParaNaoEnviar } from "./campanha.ts";

const agora = new Date("2026-10-28T12:00:00Z");

Deno.test("agendada com hora vencida sai; futura e sem hora não", () => {
  assertEquals(agendadaVencida({ status: "scheduled", scheduled_at: "2026-10-28T11:59:00Z" }, agora), true);
  assertEquals(agendadaVencida({ status: "scheduled", scheduled_at: "2026-10-28T12:00:00Z" }, agora), true);
  assertEquals(agendadaVencida({ status: "scheduled", scheduled_at: "2026-10-28T12:01:00Z" }, agora), false);
  assertEquals(agendadaVencida({ status: "scheduled", scheduled_at: null }, agora), false);
  assertEquals(agendadaVencida({ status: "draft", scheduled_at: "2026-10-28T11:00:00Z" }, agora), false);
  assertEquals(agendadaVencida({ status: "scheduled", scheduled_at: "nunca" }, agora), false);
});

Deno.test("concluída, cancelada e em envio recente não saem de novo", () => {
  assertEquals(motivoParaNaoEnviar({ status: "completed" }, agora), "Campanha já concluída.");
  assertEquals(motivoParaNaoEnviar({ status: "draft", is_demo: true }, agora), "Campanha de demonstração não é enviada.");
  assertEquals(motivoParaNaoEnviar({ status: "cancelled" }, agora), "Campanha cancelada.");
  assertEquals(motivoParaNaoEnviar({ status: "sending", started_at: "2026-10-28T11:55:00Z" }, agora), "Campanha já está em envio.");
});

Deno.test("em envio travado há mais de 10 min pode retomar", () => {
  assertEquals(motivoParaNaoEnviar({ status: "sending", started_at: "2026-10-28T11:40:00Z" }, agora), null);
  assertEquals(motivoParaNaoEnviar({ status: "scheduled" }, agora), null);
  assertEquals(motivoParaNaoEnviar({ status: "draft" }, agora), null);
});
