#!/usr/bin/env node
import { readdir, readFile, writeFile } from "node:fs/promises";
import { join } from "node:path";

const [sourceRoot, outputPath] = process.argv.slice(2);
if (!sourceRoot || !outputPath) throw new Error("Usage: extract_ui_strings.mjs <swift-source-root> <output.json>");

async function swiftFiles(directory) {
  const entries = await readdir(directory, { withFileTypes: true });
  const nested = await Promise.all(entries.map((entry) => {
    const path = join(directory, entry.name);
    return entry.isDirectory() ? swiftFiles(path) : entry.name.endsWith(".swift") ? [path] : [];
  }));
  return nested.flat();
}

const escaped = /(?:copy|AppStrings\.text)\(\s*"((?:\\.|[^"\\])*)"\s*,\s*"((?:\\.|[^"\\])*)"/g;
const pairs = new Map();
for (const path of await swiftFiles(sourceRoot)) {
  const content = await readFile(path, "utf8");
  for (const match of content.matchAll(escaped)) {
    const zh = match[1].replace(/\\"/g, "\"");
    const en = match[2].replace(/\\"/g, "\"");
    if (!pairs.has(zh)) pairs.set(zh, en);
  }
}
await writeFile(outputPath, `${JSON.stringify([...pairs].map(([zh, en]) => ({ zh, en })), null, 2)}\n`);
console.error(`Extracted ${pairs.size} unique UI strings`);
