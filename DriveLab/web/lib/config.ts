// Tipos e validação da configuração remota do Drive Lab.
// Espelha DriveConfig em Sources/Core/RemoteConfig.swift. Sem dependências,
// para rodar no Next.js e nos testes com `node --test`.

export type Place = { id: string; name: string; latitude: number; longitude: number };

export type Command = {
  id: string;
  title: string;
  url: string;
  symbol?: string;
  method?: "GET" | "POST" | "PUT" | "PATCH" | "DELETE";
  body?: string;
  kind?: "action" | "toggle";
  offURL?: string;
  offBody?: string;
  auth?: "none" | "bearer" | "panel";
  headers?: Record<string, string>;
};

export type Site = { id: string; title: string; url: string };

export type DriveConfig = {
  schema: 1;
  title?: string;
  greeting?: string;
  note?: string;
  places?: Place[];
  commands?: Command[];
  sites?: Site[];
  updatedAt?: string;
};

export type Validation = { ok: true; config: DriveConfig } | { ok: false; errors: string[] };

const METHODS = ["GET", "POST", "PUT", "PATCH", "DELETE"];
const KINDS = ["action", "toggle"];
const AUTHS = ["none", "bearer", "panel"];
const SECRET_HEADER = /^(authorization|x-api-key|api-key|cookie)$/i;

const isObject = (v: unknown): v is Record<string, unknown> => typeof v === "object" && v !== null && !Array.isArray(v);
const isText = (v: unknown, max = 200): v is string => typeof v === "string" && v.trim().length > 0 && v.length <= max;

/** Endereço aceito: HTTPS absoluto ou caminho do próprio painel ("/api/..."). */
export function isAllowedURL(value: unknown): boolean {
  if (typeof value !== "string") return false;
  if (value.startsWith("/") && !value.startsWith("//")) return true;
  try {
    const u = new URL(value);
    return u.protocol === "https:" && u.hostname.length > 0 && !u.username && !u.password;
  } catch {
    return false;
  }
}

export function validateConfig(input: unknown): Validation {
  const errors: string[] = [];
  if (!isObject(input)) return { ok: false, errors: ["A configuração deve ser um objeto JSON."] };
  if (input.schema !== 1) errors.push('"schema" deve ser 1.');
  for (const key of ["title", "greeting", "note", "updatedAt"]) {
    if (input[key] !== undefined && typeof input[key] !== "string") errors.push(`"${key}" deve ser texto.`);
  }

  const ids = new Set<string>();
  const unique = (where: string, id: unknown) => {
    if (!isText(id, 80)) return errors.push(`${where}: "id" obrigatório.`);
    if (ids.has(`${where}:${id}`)) errors.push(`${where}: id "${id}" repetido.`);
    ids.add(`${where}:${id}`);
  };

  if (input.places !== undefined) {
    if (!Array.isArray(input.places)) errors.push('"places" deve ser uma lista.');
    else input.places.forEach((p, i) => {
      const at = `Local ${i + 1}`;
      if (!isObject(p)) return errors.push(`${at}: objeto inválido.`);
      unique("Local", p.id);
      if (!isText(p.name, 60)) errors.push(`${at}: "name" obrigatório.`);
      if (typeof p.latitude !== "number" || p.latitude < -90 || p.latitude > 90) errors.push(`${at}: latitude inválida.`);
      if (typeof p.longitude !== "number" || p.longitude < -180 || p.longitude > 180) errors.push(`${at}: longitude inválida.`);
    });
  }

  if (input.commands !== undefined) {
    if (!Array.isArray(input.commands)) errors.push('"commands" deve ser uma lista.');
    else input.commands.forEach((c, i) => {
      const at = `Comando ${i + 1}`;
      if (!isObject(c)) return errors.push(`${at}: objeto inválido.`);
      unique("Comando", c.id);
      if (!isText(c.title, 60)) errors.push(`${at}: "title" obrigatório.`);
      if (!isAllowedURL(c.url)) errors.push(`${at}: "url" deve ser HTTPS ou começar com /.`);
      if (c.offURL !== undefined && !isAllowedURL(c.offURL)) errors.push(`${at}: "offURL" deve ser HTTPS ou começar com /.`);
      if (c.method !== undefined && !METHODS.includes(c.method as string)) errors.push(`${at}: método inválido.`);
      if (c.kind !== undefined && !KINDS.includes(c.kind as string)) errors.push(`${at}: "kind" deve ser action ou toggle.`);
      if (c.auth !== undefined && !AUTHS.includes(c.auth as string)) errors.push(`${at}: "auth" deve ser none, bearer ou panel.`);
      if (c.headers !== undefined) {
        if (!isObject(c.headers)) errors.push(`${at}: "headers" deve ser um objeto.`);
        else for (const name of Object.keys(c.headers)) {
          if (SECRET_HEADER.test(name)) errors.push(`${at}: o cabeçalho "${name}" parece um segredo. Tokens não podem ir no JSON público.`);
        }
      }
    });
  }

  if (input.sites !== undefined) {
    if (!Array.isArray(input.sites)) errors.push('"sites" deve ser uma lista.');
    else input.sites.forEach((s, i) => {
      const at = `Site ${i + 1}`;
      if (!isObject(s)) return errors.push(`${at}: objeto inválido.`);
      unique("Site", s.id);
      if (!isText(s.title, 40)) errors.push(`${at}: "title" obrigatório.`);
      if (typeof s.url !== "string" || !s.url.startsWith("https://") || !isAllowedURL(s.url)) errors.push(`${at}: "url" deve ser HTTPS.`);
    });
  }

  return errors.length ? { ok: false, errors } : { ok: true, config: input as unknown as DriveConfig };
}

/** Converte caminhos relativos ("/api/ping") em endereços absolutos do painel. */
export function absolutize(config: DriveConfig, origin: string): DriveConfig {
  const fix = (u?: string) => (u && u.startsWith("/") && !u.startsWith("//") ? origin.replace(/\/$/, "") + u : u);
  return {
    ...config,
    commands: config.commands?.map((c) => ({ ...c, url: fix(c.url)!, offURL: fix(c.offURL) })),
  };
}

/** Prefere a variável DRIVELAB_CONFIG; se ausente ou inválida, usa o arquivo padrão. */
export function resolveConfig(envValue: string | undefined, fallback: unknown): { config: DriveConfig; source: string; errors: string[] } {
  if (envValue && envValue.trim()) {
    try {
      const parsed = validateConfig(JSON.parse(envValue));
      if (parsed.ok) return { config: parsed.config, source: "env", errors: [] };
      const base = validateConfig(fallback);
      return { config: base.ok ? base.config : { schema: 1 }, source: "file", errors: parsed.errors };
    } catch {
      const base = validateConfig(fallback);
      return { config: base.ok ? base.config : { schema: 1 }, source: "file", errors: ["DRIVELAB_CONFIG não é JSON válido."] };
    }
  }
  const base = validateConfig(fallback);
  return base.ok ? { config: base.config, source: "file", errors: [] } : { config: { schema: 1 }, source: "empty", errors: base.errors };
}
