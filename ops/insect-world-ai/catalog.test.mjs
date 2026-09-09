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
