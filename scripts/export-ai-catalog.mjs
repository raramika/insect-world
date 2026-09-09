import { readFile, writeFile } from "node:fs/promises";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const sourcePath = join(root, "ios/InsectWorld/Resources/MetalAssets/catalog.en.json");
const outputPath = join(root, "ops/insect-world-ai/catalog.json");
const checkOnly = process.argv.includes("--check");
const source = JSON.parse(await readFile(sourcePath, "utf8"));

const species = Object.fromEntries(source.insects.map((insect) => [insect.id, {
  name: insect.name,
  latin: insect.latin,
  order: insect.order,
  summary: insect.summary,
  ecology: insect.ecology,
  trivia: insect.trivia,
  metamorphosis: insect.metamorphosis,
  range: insect.range,
  status: insect.status,
  facts: insect.facts.map(({ key, value }) => ({ key, value })),
  hotspots: insect.hotspots.map(({ label, note }) => ({ label, note })),
  lifeCycle: insect.lifecycle,
  guide: source.guides[insect.id] ?? null,
}]));

const output = {
  version: 1,
  language: "en",
  species,
};

const serialized = `${JSON.stringify(output)}\n`;
if (checkOnly) {
  const existing = await readFile(outputPath, "utf8");
  if (existing !== serialized) throw new Error("ops/insect-world-ai/catalog.json is stale; run npm run export:ai-catalog");
  console.log(`Verified ${Object.keys(species).length} canonical AI species records`);
} else {
  await writeFile(outputPath, serialized);
  console.log(`Exported ${Object.keys(species).length} canonical AI species records`);
}
