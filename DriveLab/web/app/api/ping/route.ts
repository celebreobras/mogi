import { NextResponse } from "next/server";

export const dynamic = "force-dynamic";

/** Teste de latência e conectividade, sem autenticação e sem dados pessoais. */
export function GET() {
  return NextResponse.json(
    { ok: true, service: "drivelab", time: new Date().toISOString(), region: process.env.VERCEL_REGION ?? "local" },
    { headers: { "Cache-Control": "no-store", "Access-Control-Allow-Origin": "*" } },
  );
}
