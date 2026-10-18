/**
 * 按物种 id 从权威目录里取出发给模型的资料。
 *
 * id 来自客户端，必须用 Object.hasOwn 判断：普通对象按键取值会顺着原型链走，
 * "__proto__"、"constructor"、"toString" 这类 id 都能取到东西，于是绕过
 * 「未知物种」检查，带着一份空资料去调用付费的模型接口。
 */
export function clean(value, maximum) {
  return typeof value === "string" ? value.trim().slice(0, maximum) : "";
}

export function catalogContext(catalog, speciesID) {
  const all = catalog?.species;
  if (!all || typeof speciesID !== "string" || !Object.hasOwn(all, speciesID)) return null;
  const species = all[speciesID];
  if (!species || typeof species !== "object") return null;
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
