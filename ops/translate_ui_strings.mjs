#!/usr/bin/env node
import { readFile, writeFile } from "node:fs/promises";

const [inputPath, outputPath, targetLanguage] = process.argv.slice(2);
const keyPath = process.env.DEEPSEEK_KEY_FILE || "/www/server/insect-world-ai/deepseek.key";
const model = process.env.DEEPSEEK_MODEL || "deepseek-v4-flash";
const names = { "zh-Hant": "Traditional Chinese for Taiwan", ja: "Japanese", ko: "Korean", es: "Spanish", ar: "Arabic in Modern Standard Arabic" };
if (!inputPath || !outputPath || !names[targetLanguage]) throw new Error("Usage: translate_ui_strings.mjs <input.json> <output.json> <target-language>");

const source = JSON.parse(await readFile(inputPath, "utf8"));
const apiKey = (await readFile(keyPath, "utf8")).trim();
const result = {};

function stripFence(text) {
  return text.trim().replace(/^```(?:json)?\s*/i, "").replace(/\s*```$/, "");
}

for (let offset = 0; offset < source.length; offset += 24) {
  const batch = source.slice(offset, offset + 24);
  const prompt = [
    `Translate every value in this JSON object into ${names[targetLanguage]} for a native iPhone/iPad insect learning app.`,
    "Return only a JSON object with exactly the same keys. Preserve Swift interpolation such as \\(name), numbers, punctuation, proper nouns, brand names, and Markdown markers.",
    "Use concise natural labels that fit a mobile interface. Do not leave Chinese or English source text untranslated unless it is a scientific name, an acronym, or a proper name.",
    JSON.stringify(Object.fromEntries(batch.map(({ zh, en }) => [zh, en]))),
  ].join("\n");
  const response = await fetch("https://api.deepseek.com/chat/completions", {
    method: "POST",
    headers: { "Content-Type": "application/json", Authorization: `Bearer ${apiKey}` },
    body: JSON.stringify({
      model,
      thinking: { type: "disabled" },
      temperature: 0.1,
      max_tokens: 5000,
      messages: [
        { role: "system", content: "You are a professional localisation editor. Output strict JSON only." },
        { role: "user", content: prompt },
      ],
    }),
  });
  const body = await response.json();
  const translated = JSON.parse(stripFence(body?.choices?.[0]?.message?.content || ""));
  for (const { zh } of batch) {
    const value = translated[zh] ?? translated[zh.replaceAll("\\(", "(")];
    if (typeof value !== "string" || !value.trim()) throw new Error(`Missing translation for ${zh}`);
    result[zh] = value.trim();
  }
  await writeFile(outputPath, `${JSON.stringify(result, null, 2)}\n`);
  console.error(`[${targetLanguage}] ${Math.min(offset + batch.length, source.length)}/${source.length}`);
}
