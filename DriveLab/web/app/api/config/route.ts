import { NextResponse, type NextRequest } from "next/server";
import { absolutize } from "@/lib/config";
import { loadConfig } from "@/lib/load";

export const dynamic = "force-dynamic";

/** JSON público lido pelo app e pelos widgets. Nunca contém tokens. */
export function GET(request: NextRequest) {
  const { config, source, errors } = loadConfig();
  const body = absolutize(config, request.nextUrl.origin);
  return NextResponse.json(body, {
    headers: {
      "Cache-Control": "public, s-maxage=60, stale-while-revalidate=300",
      "Access-Control-Allow-Origin": "*",
      "X-DriveLab-Config-Source": source,
      ...(errors.length ? { "X-DriveLab-Config-Warnings": String(errors.length) } : {}),
    },
  });
}
