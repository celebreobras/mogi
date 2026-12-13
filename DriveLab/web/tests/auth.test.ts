import { test } from "node:test";
import assert from "node:assert/strict";
import { checkBearer, forwardVariable } from "../lib/auth.ts";

const token = "0123456789abcdef0123456789abcdef";

test("bearer", () => {
  assert.equal(checkBearer(`Bearer ${token}`, token), "ok");
  assert.equal(checkBearer(`bearer  ${token} `, token), "ok");
  assert.equal(checkBearer("Bearer errado", token), "unauthorized");
  assert.equal(checkBearer(null, token), "unauthorized");
  assert.equal(checkBearer(`Bearer ${token}`, undefined), "not-configured");
  assert.equal(checkBearer("Bearer curto", "curto"), "not-configured");
});

test("nome da variável de encaminhamento", () => {
  assert.equal(forwardVariable("portao-casa"), "DRIVELAB_FORWARD_PORTAO_CASA");
  assert.equal(forwardVariable("../x"), null);
  assert.equal(forwardVariable(""), null);
});
