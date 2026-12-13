import { createHash, timingSafeEqual } from "node:crypto";

export type AuthResult = "ok" | "not-configured" | "unauthorized";

/** Compara "Authorization: Bearer <token>" em tempo constante. */
export function checkBearer(header: string | null | undefined, expected: string | undefined): AuthResult {
  if (!expected || expected.length < 16) return "not-configured";
  const match = /^Bearer\s+(.+)$/i.exec(header ?? "");
  if (!match) return "unauthorized";
  const a = createHash("sha256").update(match[1].trim()).digest();
  const b = createHash("sha256").update(expected).digest();
  return timingSafeEqual(a, b) ? "ok" : "unauthorized";
}

/** Nome da variável de encaminhamento: "portao-casa" → DRIVELAB_FORWARD_PORTAO_CASA. */
export function forwardVariable(id: string): string | null {
  if (!/^[a-z0-9][a-z0-9._-]{0,40}$/i.test(id)) return null;
  return "DRIVELAB_FORWARD_" + id.toUpperCase().replace(/[^A-Z0-9]/g, "_");
}
