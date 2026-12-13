"use client";

import { useEffect, useMemo, useState } from "react";
import { validateConfig, type DriveConfig, type Place, type Command } from "@/lib/config";

type Weather = { temp: number; code: number; time: number; isDay: boolean } | null;

// Mesma tradução de códigos WMO usada no app (Sources/Core/Weather.swift).
function condition(code: number): string {
  if (code === 0) return "Céu limpo";
  if (code === 1) return "Predomínio de sol";
  if (code === 2) return "Parcialmente nublado";
  if (code === 3) return "Nublado";
  if ([45, 48].includes(code)) return "Neblina";
  if ([51, 53, 55, 56, 57].includes(code)) return "Garoa";
  if ([61, 63, 66].includes(code)) return "Chuva";
  if ([65, 67].includes(code)) return "Chuva forte";
  if ([80, 81, 82].includes(code)) return "Pancadas de chuva";
  if ([71, 73, 75, 77, 85, 86].includes(code)) return "Neve";
  if (code === 95) return "Trovoadas";
  if ([96, 99].includes(code)) return "Trovoadas com granizo";
  return "Sem descrição";
}

const DEFAULT_PLACES: Place[] = [
  { id: "sbc", name: "São Bernardo", latitude: -23.69, longitude: -46.55 },
  { id: "alphaville", name: "Alphaville", latitude: -23.5, longitude: -46.85 },
];
const PAGES = ["Clima", "Hora", "Vaga", "Comando", "Registro"];
const hhmm = (d: Date) => d.toLocaleTimeString("pt-BR", { hour: "2-digit", minute: "2-digit" });
const hhmmss = (d: Date) => d.toLocaleTimeString("pt-BR");

function elapsed(from: number, now: number) {
  const s = Math.max(0, Math.floor((now - from) / 1000));
  const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), r = s % 60;
  return (h ? `${h}:${String(m).padStart(2, "0")}` : `${m}`) + `:${String(r).padStart(2, "0")}`;
}

export default function Panel({ published, warnings, tokenConfigured }: { published: DriveConfig; warnings: string[]; tokenConfigured: boolean }) {
  const [carPlay, setCarPlay] = useState(true);
  const [now, setNow] = useState(() => Date.now());
  const [placeIndex, setPlaceIndex] = useState(0);
  const [weather, setWeather] = useState<Weather>(null);
  const [weatherError, setWeatherError] = useState<string | null>(null);
  const [parkStart, setParkStart] = useState<number | null>(null);
  const [lastPark, setLastPark] = useState<number | null>(null);
  const [page, setPage] = useState(0);
  const [taps, setTaps] = useState(0);
  const [lastTap, setLastTap] = useState<Date | null>(null);
  const [commandResult, setCommandResult] = useState<{ ok: boolean; text: string; at: Date } | null>(null);
  const [token, setToken] = useState("");
  const [draft, setDraft] = useState(() => JSON.stringify(published, null, 2));
  const [copied, setCopied] = useState(false);
  const [ping, setPing] = useState<string | null>(null);
  const [events, setEvents] = useState<string[]>([]);

  const places = published.places?.length ? published.places : DEFAULT_PLACES;
  const place = places[placeIndex % places.length];
  const command: Command | undefined = published.commands?.[0];

  const log = (text: string) => setEvents((e) => [`${hhmmss(new Date())} · ${text}`, ...e].slice(0, 6));

  useEffect(() => {
    const id = setInterval(() => setNow(Date.now()), 1000);
    return () => clearInterval(id);
  }, []);

  useEffect(() => {
    setToken(sessionStorage.getItem("drivelab.token") ?? "");
  }, []);

  useEffect(() => {
    let cancelled = false;
    const url = `https://api.open-meteo.com/v1/forecast?latitude=${place.latitude.toFixed(2)}&longitude=${place.longitude.toFixed(2)}&current=temperature_2m,weather_code,is_day&timeformat=unixtime&timezone=auto`;
    setWeatherError(null);
    fetch(url, { cache: "no-store" })
      .then((r) => (r.ok ? r.json() : Promise.reject(new Error(`HTTP ${r.status}`))))
      .then((j) => {
        if (cancelled) return;
        setWeather({ temp: j.current.temperature_2m, code: j.current.weather_code, time: j.current.time, isDay: j.current.is_day === 1 });
      })
      .catch(() => !cancelled && setWeatherError("sem conexão"));
    return () => { cancelled = true; };
  }, [place.latitude, place.longitude]);

  const validation = useMemo(() => {
    try {
      return validateConfig(JSON.parse(draft));
    } catch {
      return { ok: false as const, errors: ["JSON inválido."] };
    }
  }, [draft]);

  async function runCommand() {
    if (!command) return;
    const url = command.url;
    const sameOrigin = url.startsWith("/") || url.startsWith(location.origin);
    if (!sameOrigin) {
      setCommandResult({ ok: true, text: "Simulado (destino externo)", at: new Date() });
      log(`Comando simulado: ${command.title}`);
      return;
    }
    const headers: Record<string, string> = {};
    if (command.auth === "panel" || command.auth === "bearer") headers.Authorization = `Bearer ${token}`;
    if (command.body) headers["Content-Type"] = "application/json";
    const started = performance.now();
    try {
      const r = await fetch(url, { method: command.method ?? "POST", headers, body: command.method === "GET" ? undefined : command.body });
      const ms = Math.round(performance.now() - started);
      setCommandResult({ ok: r.ok, text: `HTTP ${r.status} · ${ms} ms`, at: new Date() });
      log(`${command.title}: HTTP ${r.status}`);
    } catch {
      setCommandResult({ ok: false, text: "Falha de rede", at: new Date() });
    }
  }

  async function testPing() {
    const started = performance.now();
    try {
      const r = await fetch("/api/ping", { cache: "no-store" });
      const j = await r.json();
      setPing(`HTTP ${r.status} · ${Math.round(performance.now() - started)} ms · região ${j.region}`);
    } catch {
      setPing("Falha de rede");
    }
  }

  const date = new Date(now);
  const weatherLine = weather ? condition(weather.code) : weatherError ? `Erro: ${weatherError}` : "Consultando…";

  return (
    <>
      <section className="section">
        <div className="row">
          <div>
            <span className="eyebrow">Simulador</span>
            <h2>Widgets na central</h2>
          </div>
          <span className="spacer" />
          <label className="switch">
            <input type="checkbox" checked={carPlay} onChange={(e) => setCarPlay(e.target.checked)} />
            Aparência CarPlay
          </label>
        </div>
        <p className="muted">
          Prévia aproximada para planejar layout e interação. Não substitui o teste no veículo: a central pode esmaecer widgets ou ignorar toques.
        </p>

        <div className={carPlay ? "carplay" : ""} style={{ marginTop: 18 }}>
          <div className="grid" style={{ marginTop: 0 }}>
            <div>
              <div className="widget">
                <div className="w-head"><span className="dot" />{place.name}</div>
                <div className="w-big">{weather ? `${Math.round(weather.temp)}°` : "—"}</div>
                <div className="w-line">{weatherLine}</div>
                <div className="w-sub">{weather ? `Atualizado ${hhmm(new Date(weather.time * 1000))}` : " "}</div>
                <button className="w-btn" onClick={() => { setPlaceIndex((i) => i + 1); log("Alternar cidade"); }}>⇄ Alternar</button>
              </div>
              <div className="caption">Clima no trajeto</div>
            </div>

            <div>
              <div className="widget">
                <div className="w-head"><span className="dot" />Vaga{parkStart && <span className="tail">desde {hhmm(new Date(parkStart))}</span>}</div>
                <div className="w-big">{parkStart ? elapsed(parkStart, now) : lastPark !== null ? `${lastPark} min` : "Livre"}</div>
                <div className="w-sub">{parkStart ? "Em andamento" : lastPark !== null ? "Última parada" : "Inicie ao estacionar"}</div>
                <button
                  className={`w-btn ${parkStart ? "dark" : "solid"}`}
                  onClick={() => {
                    if (parkStart) { setLastPark(Math.floor((Date.now() - parkStart) / 60000)); setParkStart(null); log("Estacionamento encerrado"); }
                    else { setParkStart(Date.now()); log("Estacionamento iniciado"); }
                  }}
                >{parkStart ? "■ Encerrar" : "▶ Iniciar"}</button>
              </div>
              <div className="caption">Tempo na vaga</div>
            </div>

            <div>
              <div className="widget">
                <div className="w-head"><span className="dot" />Comando</div>
                <div className="w-line" style={{ fontSize: 16, fontWeight: 600, marginTop: "auto" }}>{command?.title ?? "Sem comando"}</div>
                <div className="w-sub" style={{ color: commandResult ? (commandResult.ok ? "var(--positive)" : "var(--negative)") : undefined }}>
                  {commandResult ? `${commandResult.text} · ${hhmm(commandResult.at)}` : "Nunca executado"}
                </div>
                <button className="w-btn solid" onClick={runCommand} disabled={!command}>ϟ Executar</button>
              </div>
              <div className="caption">Comando</div>
            </div>

            <div>
              <div className="widget">
                <div className="w-head"><span className="dot" />{PAGES[page]}<span className="dots">{PAGES.map((p, i) => <i key={p} className={i === page ? "on" : ""} />)}</span></div>
                <div className="w-big" style={{ fontSize: 32 }}>
                  {page === 0 && (weather ? `${Math.round(weather.temp)}°` : "—")}
                  {page === 1 && hhmm(date)}
                  {page === 2 && (parkStart ? elapsed(parkStart, now) : "Livre")}
                  {page === 3 && <span style={{ fontSize: 17, fontWeight: 600 }}>{command?.title ?? "—"}</span>}
                  {page === 4 && <span style={{ fontSize: 15, fontWeight: 600 }}>{events[0]?.split(" · ")[1] ?? "Registro vazio"}</span>}
                </div>
                <div className="w-sub">
                  {page === 0 && `${place.name} · ${weatherLine}`}
                  {page === 1 && date.toLocaleDateString("pt-BR", { weekday: "long", day: "numeric", month: "short" })}
                  {page === 2 && (parkStart ? `Desde ${hhmm(new Date(parkStart))}` : "Sem parada")}
                  {page === 3 && (commandResult?.text ?? "Nunca executado")}
                  {page === 4 && (events[0]?.split(" · ")[0] ?? " ")}
                </div>
                <button className="w-btn" onClick={() => setPage((p) => (p + 1) % PAGES.length)}>› Próximo</button>
              </div>
              <div className="caption">Painel rotativo</div>
            </div>

            <div>
              <div className="widget">
                <div className="w-head"><span className="dot" />Diagnóstico</div>
                <div className="w-big" style={{ fontSize: 30 }}>{taps} <span style={{ fontSize: 12, color: "var(--muted)" }}>{taps === 1 ? "toque" : "toques"}</span></div>
                <div className="w-line">{lastTap ? `Último ${hhmmss(lastTap)}` : "Nenhum toque"}</div>
                <div className="w-sub">{carPlay ? "cor · fundo não · escuro" : "cor · fundo sim · claro"}</div>
                <button className="w-btn solid" onClick={() => { setTaps((t) => t + 1); setLastTap(new Date()); log("Toque de diagnóstico"); }}>☝ Testar toque</button>
              </div>
              <div className="caption">Diagnóstico</div>
            </div>
          </div>
        </div>
        {events.length > 0 && <p className="muted" style={{ marginTop: 14, fontSize: 12 }}>{events.join("  ·  ")}</p>}
      </section>

      <section className="section">
        <span className="eyebrow">Configuração remota</span>
        <h2>Locais, comandos e atalhos</h2>
        <p className="muted">
          O app lê <code>/api/config</code>. Edite abaixo, valide e publique de um destes jeitos: cole o JSON na variável <code>DRIVELAB_CONFIG</code> na Vercel
          (vale no próximo deploy) ou peça ao Claude para atualizar <code>web/config/drivelab.json</code>. Nunca inclua tokens: o JSON é público.
        </p>
        {warnings.length > 0 && <ul className="errors">{warnings.map((w) => <li key={w}>Configuração publicada: {w}</li>)}</ul>}
        <div style={{ marginTop: 16 }}>
          <textarea value={draft} onChange={(e) => setDraft(e.target.value)} spellCheck={false} aria-label="Configuração em JSON" />
        </div>
        <div className="row" style={{ marginTop: 12 }}>
          <button className="btn" disabled={!validation.ok} onClick={async () => {
            await navigator.clipboard.writeText(JSON.stringify(JSON.parse(draft)));
            setCopied(true);
            setTimeout(() => setCopied(false), 2000);
          }}>{copied ? "Copiado" : "Copiar JSON compacto"}</button>
          <button className="btn ghost" disabled={!validation.ok} onClick={() => setDraft(JSON.stringify(JSON.parse(draft), null, 2))}>Formatar</button>
          <button className="btn ghost" onClick={() => setDraft(JSON.stringify(published, null, 2))}>Restaurar publicado</button>
        </div>
        {validation.ok
          ? <p className="status ok">Configuração válida.</p>
          : <ul className="errors">{validation.errors.map((e) => <li key={e}>{e}</li>)}</ul>}
      </section>

      <section className="section">
        <span className="eyebrow">API</span>
        <h2>Endpoints</h2>
        <div className="surface" style={{ marginTop: 12 }}>
          <table>
            <tbody>
              <tr><td><code>GET /api/config</code></td><td>Configuração pública (cache de 60 s na CDN).</td></tr>
              <tr><td><code>GET /api/ping</code></td><td>Latência e região. Sem autenticação.</td></tr>
              <tr><td><code>POST /api/command/echo</code></td><td>Devolve o corpo recebido. Exige <code>Authorization: Bearer</code>.</td></tr>
              <tr><td><code>POST /api/command/:id</code></td><td>Encaminha para <code>DRIVELAB_FORWARD_ID</code>, com o token do destino guardado só no servidor.</td></tr>
            </tbody>
          </table>
          <div className="row" style={{ marginTop: 16 }}>
            <button className="btn ghost" onClick={testPing}>Testar ping</button>
            {ping && <span className="muted">{ping}</span>}
          </div>
          <div className="row" style={{ marginTop: 16 }}>
            <input
              type="password"
              placeholder={tokenConfigured ? "Token do painel (para testar o eco)" : "DRIVELAB_TOKEN ainda não configurado na Vercel"}
              value={token}
              onChange={(e) => { setToken(e.target.value); sessionStorage.setItem("drivelab.token", e.target.value); }}
              autoComplete="off"
            />
          </div>
          <p className="muted" style={{ marginTop: 8, fontSize: 12 }}>O token fica só nesta aba do navegador (sessionStorage) e é usado pelo widget Comando do simulador.</p>
        </div>
      </section>

      <section className="section">
        <p className="muted" style={{ fontSize: 12 }}>
          Dados meteorológicos: <a href="https://open-meteo.com/">Open-Meteo</a> · CC BY 4.0. Painel sem banco de dados, sem login e sem coleta de dados.
        </p>
      </section>
    </>
  );
}
