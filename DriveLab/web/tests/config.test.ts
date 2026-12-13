import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { validateConfig, absolutize, resolveConfig, isAllowedURL } from "../lib/config.ts";

const file = JSON.parse(readFileSync(new URL("../config/drivelab.json", import.meta.url), "utf8"));

test("arquivo padrão é válido", () => {
  const r = validateConfig(file);
  assert.equal(r.ok, true, r.ok ? "" : r.errors.join("; "));
});

test("URLs aceitas e recusadas", () => {
  assert.ok(isAllowedURL("https://example.com/x"));
  assert.ok(isAllowedURL("/api/ping"));
  assert.ok(!isAllowedURL("//evil.com"));
  assert.ok(!isAllowedURL("http://example.com"));
  assert.ok(!isAllowedURL("https://u:p@example.com"));
  assert.ok(!isAllowedURL("javascript:alert(1)"));
});

test("recusa segredo em cabeçalho e campos inválidos", () => {
  const r = validateConfig({
    schema: 1,
    commands: [{ id: "a", title: "A", url: "https://a.com", headers: { Authorization: "Bearer x" } }, { id: "a", title: "", url: "http://b" }],
    places: [{ id: "p", name: "P", latitude: 120, longitude: 0 }],
  });
  assert.equal(r.ok, false);
  if (!r.ok) {
    assert.ok(r.errors.some((e) => e.includes("segredo")));
    assert.ok(r.errors.some((e) => e.includes("repetido")));
    assert.ok(r.errors.some((e) => e.includes("latitude")));
    assert.ok(r.errors.some((e) => e.includes('"url"')));
  }
  assert.equal(validateConfig({ schema: 2 }).ok, false);
  assert.equal(validateConfig([]).ok, false);
});

test("caminhos relativos viram absolutos", () => {
  const c = absolutize({ schema: 1, commands: [{ id: "x", title: "X", url: "/api/ping" }, { id: "y", title: "Y", url: "https://k.com" }] }, "https://painel.vercel.app/");
  assert.equal(c.commands?.[0].url, "https://painel.vercel.app/api/ping");
  assert.equal(c.commands?.[1].url, "https://k.com");
});

test("variável de ambiente tem prioridade e é validada", () => {
  assert.equal(resolveConfig('{"schema":1,"note":"env"}', file).config.note, "env");
  const bad = resolveConfig("{nao json", file);
  assert.equal(bad.source, "file");
  assert.equal(bad.errors.length, 1);
  assert.equal(resolveConfig(undefined, file).source, "file");
});
