import { loadConfig } from "@/lib/load";
import Panel from "./panel";

export const dynamic = "force-dynamic";

export default function Page() {
  const { config, source, errors } = loadConfig();
  return (
    <main>
      <div className="hero">
        <div>
          <span className="eyebrow">Drive Lab · painel</span>
          <h1>Central de testes</h1>
          <p className="muted">
            Prévia dos widgets, configuração remota e comandos autenticados. Opcional: o app funciona sem este painel.
          </p>
        </div>
        <span className="spacer" />
        <span className="badge">Configuração: {source === "env" ? "variável DRIVELAB_CONFIG" : "config/drivelab.json"}</span>
      </div>
      <Panel published={config} warnings={errors} tokenConfigured={Boolean(process.env.DRIVELAB_TOKEN && process.env.DRIVELAB_TOKEN.length >= 16)} />
    </main>
  );
}
