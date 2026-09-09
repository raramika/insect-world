import http from "node:http";
import { readFile } from "node:fs/promises";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { createAppleEntitlementVerifier } from "./entitlement.mjs";
import { QuotaStore } from "./quota.mjs";

const serviceDirectory = dirname(fileURLToPath(import.meta.url));
const host = process.env.HOST || "127.0.0.1";
const port = Number(process.env.PORT || 3017);
const keyPath = process.env.DEEPSEEK_KEY_FILE || "/www/server/insect-world-ai/deepseek.key";
const catalogPath = process.env.AI_CATALOG_FILE || join(serviceDirectory, "catalog.json");
const quotaPath = process.env.AI_QUOTA_FILE || "/www/server/insect-world-ai/quota.json";
const model = "deepseek-v4-flash";
const apiKey = (await readFile(keyPath, "utf8")).trim();
const canonicalCatalog = JSON.parse(await readFile(catalogPath, "utf8"));
const entitlementVerifier = await createAppleEntitlementVerifier();
const hourlyLimit = positiveInteger(process.env.AI_HOURLY_LIMIT, 20);
const monthlyLimit = positiveInteger(process.env.AI_MONTHLY_LIMIT, 600);
const quotaStore = await new QuotaStore({
  filePath: quotaPath,
  hourlyLimit,
  monthlyLimit,
}).init();

if (!apiKey) throw new Error("DeepSeek API key is empty");

function json(response, status, payload, headers = {}) {
  const body = JSON.stringify(payload);
  response.writeHead(status, {
    "Content-Type": "application/json; charset=utf-8",
    "Content-Length": Buffer.byteLength(body),
    "Cache-Control": "no-store",
    "X-Content-Type-Options": "nosniff",
    ...headers,
  });
  response.end(body);
}

function clientIP(request) {
  return String(request.headers["x-real-ip"] || request.socket.remoteAddress || "unknown").slice(0, 80);
}

async function readJSON(request) {
  const chunks = [];
  let size = 0;
  for await (const chunk of request) {
    size += chunk.length;
    if (size > 24 * 1024) throw new Error("BODY_TOO_LARGE");
    chunks.push(chunk);
  }
  return JSON.parse(Buffer.concat(chunks).toString("utf8"));
}

function clean(value, maximum) {
  return typeof value === "string" ? value.trim().slice(0, maximum) : "";
}

function catalogContext(speciesID) {
  const species = canonicalCatalog.species?.[speciesID];
  if (!species) return null;
  return {
    name: species.name,
    latin: species.latin,
    order: species.order,
    summary: species.summary,
    ecology: species.ecology,
    trivia: species.trivia,
    metamorphosis: species.metamorphosis,
    range: species.range,
    status: species.status,
    facts: Array.isArray(species.facts) ? species.facts.slice(0, 12).map((fact) => ({
      key: clean(fact?.key, 100), value: clean(fact?.value, 500),
    })) : [],
    hotspots: Array.isArray(species.hotspots) ? species.hotspots.slice(0, 8).map((spot) => ({
      label: clean(spot?.label, 100), note: clean(spot?.note, 500),
    })) : [],
    lifeCycle: Array.isArray(species.lifeCycle) ? species.lifeCycle.slice(0, 12).map((item) => clean(item, 200)) : [],
    guide: species.guide ? {
      lesson: Array.isArray(species.guide.lesson) ? species.guide.lesson.slice(0, 8) : [],
      motion: species.guide.motion ?? null,
      habitat: species.guide.habitat ?? null,
    } : null,
  };
}

const languageCopy = {
  zh: {
    system: "你是昆虫自然博物馆讲解员。只能依据给出的内置图鉴资料回答；证据不足时必须明确说明。表达简洁、准确、适合科普学习。不要提供医疗、中毒处理或农药防治建议，也不要声称鉴定了现实标本。",
    question: "问题", record: "内置图鉴资料",
  },
  "zh-Hant": {
    system: "你是昆蟲自然博物館講解員。只能依據提供的內建圖鑑資料回答；證據不足時必須明確說明。表達簡潔、準確、適合科普學習。不要提供醫療、中毒處理或農藥防治建議，也不要聲稱鑑定了現實標本。",
    question: "問題", record: "內建圖鑑資料",
  },
  en: {
    system: "You are an insect museum educator. Answer only from the supplied catalog record. If evidence is insufficient, clearly say so. Be concise, accurate, age-appropriate, and never provide medical, poisoning, or pesticide treatment advice. Do not claim to identify a real specimen.",
    question: "Question", record: "Bundled catalog record",
  },
  ja: {
    system: "あなたは昆虫自然博物館の解説者です。提供された内蔵図鑑の記録だけに基づいて回答してください。根拠が足りない場合は明確に伝え、簡潔で正確、年齢に配慮した説明にしてください。医療、中毒、農薬の助言や、現実の標本を同定したという主張はしないでください。",
    question: "質問", record: "内蔵図鑑の記録",
  },
  ko: {
    system: "당신은 곤충 자연박물관 해설자입니다. 제공된 내장 도감 기록만 근거로 답하세요. 근거가 부족하면 분명히 밝히고, 간결하고 정확하며 연령에 알맞게 설명하세요. 의료, 중독, 농약 조언을 하거나 실제 표본을 식별했다고 주장하지 마세요.",
    question: "질문", record: "내장 도감 기록",
  },
  es: {
    system: "Eres un educador de museo de insectos. Responde únicamente con el registro del catálogo proporcionado. Si faltan pruebas, indícalo claramente. Sé conciso, preciso y apropiado para todas las edades. No des consejos médicos, sobre intoxicaciones o pesticidas, ni afirmes identificar un espécimen real.",
    question: "Pregunta", record: "Registro del catálogo incluido",
  },
  ar: {
    system: "أنت مرشد في متحف للحشرات. أجب اعتمادًا على سجل الدليل المرفق فقط. إذا لم تكن الأدلة كافية، فاذكر ذلك بوضوح. كن موجزًا ودقيقًا ومناسبًا للتعليم العام. لا تقدّم نصائح طبية أو عن التسمم أو المبيدات، ولا تدّعِ التعرّف على عيّنة حقيقية.",
    question: "السؤال", record: "سجل الدليل المرفق",
  },
};

async function answer(request, response) {
  const ip = clientIP(request);

  let input;
  try {
    input = await readJSON(request);
  } catch (error) {
    return json(response, error.message === "BODY_TOO_LARGE" ? 413 : 400, { error: "INVALID_REQUEST" });
  }

  const question = clean(input?.question, 600);
  const language = Object.hasOwn(languageCopy, input?.language) ? input.language : "zh";
  const copy = languageCopy[language];
  const speciesID = clean(input?.speciesID, 120);
  const context = catalogContext(speciesID);
  if (!question || !context) return json(response, 400, { error: "UNKNOWN_SPECIES" });

  const entitlement = await entitlementVerifier.verify(input?.transactionJWS);
  if (!entitlement.ok) {
    const status = entitlement.error === "AI_ENTITLEMENT_NOT_READY" ? 503 : 403;
    return json(response, status, { error: entitlement.error });
  }
  const rateKey = entitlement.rateKey ? `subscription:${entitlement.rateKey}` : `ip:${ip}`;
  let quota;
  try {
    quota = await quotaStore.consume(rateKey);
  } catch (error) {
    console.error("Quota persistence failed", error?.code || "unknown_error");
    return json(response, 503, { error: "QUOTA_UNAVAILABLE" });
  }
  if (!quota.allowed) {
    return json(response, 429, { error: quota.reason }, { "Retry-After": String(quota.retryAfterSeconds) });
  }

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 28_000);
  try {
    const upstream = await fetch("https://api.deepseek.com/chat/completions", {
      method: "POST",
      signal: controller.signal,
      headers: { "Content-Type": "application/json", Authorization: `Bearer ${apiKey}` },
      body: JSON.stringify({
        model,
        thinking: { type: "disabled" },
        stream: false,
        max_tokens: 700,
        temperature: 0.25,
        messages: [
          {
            role: "system",
            content: copy.system,
          },
          {
            role: "user",
            content: `${copy.question}: ${question}\n${copy.record} (${speciesID}):\n${JSON.stringify(context)}`,
          },
        ],
      }),
    });
    const payload = await upstream.json().catch(() => null);
    const content = clean(payload?.choices?.[0]?.message?.content, 5000);
    if (!upstream.ok || !content) {
      console.error("DeepSeek upstream error", upstream.status, payload?.error?.type || "empty_response");
      return json(response, 502, { error: "AI_UNAVAILABLE" });
    }
    return json(response, 200, { answer: content, model });
  } catch (error) {
    console.error("DeepSeek request failed", error?.name || "unknown_error");
    return json(response, 504, { error: "AI_TIMEOUT" });
  } finally {
    clearTimeout(timer);
  }
}

const server = http.createServer(async (request, response) => {
  if (request.method === "GET" && request.url === "/healthz") {
    const entitlement = entitlementVerifier.configuration;
    return json(response, 200, {
      status: entitlement.ready ? "ok" : "degraded",
      model,
      catalog: { version: canonicalCatalog.version, species: Object.keys(canonicalCatalog.species ?? {}).length },
      quota: { hourlyLimit, monthlyLimit },
      entitlement: entitlement.enabled ? (entitlement.ready ? "ready" : "configuration_required") : "disabled",
    });
  }
  if (request.method === "POST" && request.url === "/api/ai/ask") return answer(request, response);
  return json(response, 404, { error: "NOT_FOUND" });
});

server.listen(port, host, () => console.log(`Insect World AI listening on ${host}:${port}`));

function positiveInteger(value, fallback) {
  const parsed = Number(value);
  return Number.isSafeInteger(parsed) && parsed > 0 ? parsed : fallback;
}
