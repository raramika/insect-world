import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import test from "node:test";

const catalogPath = join(dirname(fileURLToPath(import.meta.url)), "catalog.json");

test("canonical AI catalog contains the same complete species set as the app", async () => {
  const catalog = JSON.parse(await readFile(catalogPath, "utf8"));
  const records = Object.entries(catalog.species ?? {});
  assert.equal(catalog.version, 1);
  assert.equal(records.length, 63);
  assert.ok(records.every(([id, species]) => (
    id && species.name && species.summary && species.guide?.lesson?.length && species.guide?.habitat?.body
  )));
});

test("catalogContext resolves real species and rejects prototype keys", async () => {
  const { catalogContext } = await import("./catalog.mjs");
  const catalog = JSON.parse(await readFile(catalogPath, "utf8"));
  const [firstID, first] = Object.entries(catalog.species)[0];
  assert.equal(catalogContext(catalog, firstID)?.name, first.name);
  // 普通对象按键取值会顺着原型链走：这些 id 不能被当成物种，否则会带着空资料去调付费模型
  for (const id of ["__proto__", "constructor", "toString", "hasOwnProperty", "", "nope"]) {
    assert.equal(catalogContext(catalog, id), null, id);
  }
  assert.equal(catalogContext(catalog, 42), null);
  assert.equal(catalogContext({}, firstID), null);
});
