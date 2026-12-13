import fileConfig from "@/config/drivelab.json";
import { resolveConfig } from "@/lib/config";

/** Configuração publicada: variável DRIVELAB_CONFIG ou config/drivelab.json. */
export function loadConfig() {
  return resolveConfig(process.env.DRIVELAB_CONFIG, fileConfig);
}
