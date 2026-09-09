#!/usr/bin/env node
import { readFile, writeFile } from "node:fs/promises";

const [inputPath, outputPath, targetLanguage] = process.argv.slice(2);
const keyPath = process.env.DEEPSEEK_KEY_FILE || "/www/server/insect-world-ai/deepseek.key";
const model = process.env.DEEPSEEK_MODEL || "deepseek-v4-flash";

if (!inputPath || !outputPath || !targetLanguage) {
  throw new Error("Usage: translate_catalog.mjs <input.json> <output.json> <target-language>");
}

const languageNames = {
  "zh-Hant": "Traditional Chinese for Taiwan",
  ja: "Japanese",
  ko: "Korean",
  es: "Spanish for an international audience",
  ar: "Arabic in Modern Standard Arabic",
};
const languageName = languageNames[targetLanguage];
if (!languageName) throw new Error(`Unsupported target language: ${targetLanguage}`);

const apiKey = (await readFile(keyPath, "utf8")).trim();
const catalog = JSON.parse(await readFile(inputPath, "utf8"));
if (!apiKey) throw new Error("DeepSeek API key is empty");
const itemLimit = Math.min(catalog.insects.length, Math.max(1, Number(process.env.TRANSLATION_LIMIT || catalog.insects.length)));
const startIndex = Math.min(itemLimit, Math.max(0, Number(process.env.TRANSLATION_START || 0)));
const resumePath = process.env.TRANSLATION_RESUME_PATH;
const debugPath = process.env.TRANSLATION_DEBUG_PATH;

function translatableRecord(insect, guide) {
  return {
    insect: {
      name: insect.name,
      epithet: insect.epithet,
      summary: insect.summary,
      facts: insect.facts.map(({ key, value }) => ({ key, value })),
      hotspots: insect.hotspots.map(({ label, note }) => ({ label, note })),
      ecology: insect.ecology,
      trivia: insect.trivia,
      lifecycle: insect.lifecycle,
      range: insect.range,
      status: insect.status,
      relatives: insect.relatives,
    },
    guide: {
      lesson: guide.lesson.map(({ title, body }) => ({ title, body })),
      motion: { title: guide.motion.title, body: guide.motion.body },
      quiz: guide.quiz.map(({ question, options, explain }) => ({ question, options, explain })),
      habitat: { title: guide.habitat.title, body: guide.habitat.body },
    },
  };
}

function stripFence(text) {
  return text.trim().replace(/^```(?:json)?\s*/i, "").replace(/\s*```$/, "");
}

function normalizeCandidate(candidate) {
  // Some otherwise-complete model responses label a hotspot explanation as
  // `value` rather than `note`. The stored schema is unambiguous, so normalize
  // that harmless synonym before validating rather than discarding a full record.
  for (const hotspot of candidate?.insect?.hotspots ?? []) {
    if (typeof hotspot?.note !== "string" && typeof hotspot?.value === "string") {
      hotspot.note = hotspot.value;
    }
  }
  return candidate;
}

function sameShape(source, candidate) {
  if (typeof source === "string") return typeof candidate === "string" && candidate.trim().length > 0;
  if (Array.isArray(source)) return Array.isArray(candidate) && source.length === candidate.length && source.every((item, index) => sameShape(item, candidate[index]));
  if (source && typeof source === "object") {
    return candidate && typeof candidate === "object" && !Array.isArray(candidate)
      && Object.keys(source).every((key) => key in candidate && sameShape(source[key], candidate[key]));
  }
  return source === candidate;
}

function mergeTranslated(target, translated) {
  if (translated === undefined) return target;
  if (typeof target === "string") return translated.trim();
  if (Array.isArray(target)) return target.map((item, index) => mergeTranslated(item, translated[index]));
  if (target && typeof target === "object") {
    return Object.fromEntries(Object.entries(target).map(([key, value]) => [key, mergeTranslated(value, translated[key])]));
  }
  return target;
}

async function translate(payload, id) {
  const prompt = [
    `Translate every string value in this insect encyclopaedia record into ${languageName}.`,
    "Return only valid JSON, with exactly the same object keys, array lengths, ordering, and Markdown markers.",
    "Do not translate scientific Latin names, IDs, taxonomy codes, anchors, URL values, answer indexes, or UI identifiers; they are not included in this payload.",
    "Use age-appropriate, accurate natural-history wording. Preserve measurements and factual uncertainty. Do not add or omit facts.",
    `Record ID: ${id}`,
    JSON.stringify(payload),
  ].join("\n");

  for (let attempt = 1; attempt <= 6; attempt += 1) {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 90_000);
    try {
      const response = await fetch("https://api.deepseek.com/chat/completions", {
        method: "POST",
        signal: controller.signal,
        headers: { "Content-Type": "application/json", Authorization: `Bearer ${apiKey}` },
        body: JSON.stringify({
          model,
          thinking: { type: "disabled" },
          response_format: { type: "json_object" },
          temperature: 0.1,
          max_tokens: 12000,
          messages: [
            { role: "system", content: "You are a professional localisation editor. Output strict JSON only." },
            { role: "user", content: prompt },
          ],
        }),
      });
      const body = await response.json();
      const content = body?.choices?.[0]?.message?.content;
      let parsed = null;
      if (typeof content === "string") {
        try {
          parsed = normalizeCandidate(JSON.parse(stripFence(content)));
        } catch (error) {
          if (debugPath) await writeFile(debugPath, content);
          throw error;
        }
      }
      if (!response.ok || !sameShape(payload, parsed)) {
        if (debugPath && typeof content === "string") await writeFile(debugPath, content);
        throw new Error(`invalid translation response (${response.status})`);
      }
      return parsed;
    } catch (error) {
      if (attempt === 6) throw new Error(`${id}: ${error.message}`);
      await new Promise((resolve) => setTimeout(resolve, attempt * 1200));
    } finally {
      clearTimeout(timer);
    }
  }
}

const translated = resumePath ? JSON.parse(await readFile(resumePath, "utf8")) : structuredClone(catalog);
translated.language = targetLanguage;
for (let index = startIndex; index < itemLimit; index += 1) {
  const insect = catalog.insects[index];
  const guide = catalog.guides[insect.id];
  const source = translatableRecord(insect, guide);
  const result = await translate(source, insect.id);
  translated.insects[index] = mergeTranslated(insect, result.insect);
  translated.guides[insect.id] = mergeTranslated(guide, result.guide);
  await writeFile(outputPath, `${JSON.stringify(translated)}\n`);
  console.error(`[${targetLanguage}] ${index + 1}/${itemLimit} ${insect.id}`);
}
