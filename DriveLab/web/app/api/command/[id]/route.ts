import { NextResponse, type NextRequest } from "next/server";
import { checkBearer, forwardVariable } from "@/lib/auth";

export const dynamic = "force-dynamic";

type Context = { params: Promise<{ id: string }> };

const json = (body: unknown, status = 200) =>
  NextResponse.json(body, { status, headers: { "Cache-Control": "no-store" } });

/**
 * Executa um comando autenticado (Authorization: Bearer DRIVELAB_TOKEN).
 *
 * - "echo": devolve o corpo recebido e o horário do servidor (teste do widget).
 * - qualquer outro id: encaminha para DRIVELAB_FORWARD_<ID>, se configurado. O token
 *   do serviço de destino (DRIVELAB_FORWARD_<ID>_TOKEN) fica só no servidor.
 */
export async function POST(request: NextRequest, { params }: Context) {
  const { id } = await params;
  const auth = checkBearer(request.headers.get("authorization"), process.env.DRIVELAB_TOKEN);
  if (auth === "not-configured") return json({ ok: false, error: "DRIVELAB_TOKEN não configurado no servidor." }, 503);
  if (auth === "unauthorized") return json({ ok: false, error: "Token inválido." }, 401);

  const raw = await request.text();
  if (raw.length > 8_000) return json({ ok: false, error: "Corpo grande demais." }, 413);
  let payload: unknown = null;
  if (raw) {
    try {
      payload = JSON.parse(raw);
    } catch {
      return json({ ok: false, error: "Corpo deve ser JSON." }, 400);
    }
  }

  if (id === "echo") {
    return json({ ok: true, command: id, receivedAt: new Date().toISOString(), payload });
  }

  const variable = forwardVariable(id);
  const target = variable ? process.env[variable] : undefined;
  if (!variable || !target) return json({ ok: false, error: `Comando "${id}" não configurado.` }, 404);
  if (!target.startsWith("https://")) return json({ ok: false, error: "Destino deve ser HTTPS." }, 500);

  const headers: Record<string, string> = { "Content-Type": "application/json", "User-Agent": "DriveLab-Panel/1.0" };
  const forwardToken = process.env[`${variable}_TOKEN`];
  if (forwardToken) headers.Authorization = `Bearer ${forwardToken}`;

  const started = Date.now();
  try {
    const response = await fetch(target, {
      method: "POST",
      headers,
      body: raw || "{}",
      signal: AbortSignal.timeout(8_000),
      cache: "no-store",
    });
    return json({ ok: response.ok, command: id, status: response.status, durationMs: Date.now() - started }, response.ok ? 200 : 502);
  } catch (error) {
    const reason = error instanceof Error && error.name === "TimeoutError" ? "Tempo esgotado no destino." : "Falha ao contatar o destino.";
    return json({ ok: false, command: id, error: reason, durationMs: Date.now() - started }, 504);
  }
}

export function GET() {
  return json({ ok: false, error: "Use POST com Authorization: Bearer <token>." }, 405);
}
