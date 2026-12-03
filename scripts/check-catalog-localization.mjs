import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'

const catalogDirectory = process.argv[2]
function loadCatalog(filename) {
  const path = catalogDirectory
    ? resolve(catalogDirectory, `${filename}.json`)
    : new URL(`../ios/InsectWorld/Resources/MetalAssets/${filename}.json`, import.meta.url)
  return JSON.parse(readFileSync(path, 'utf8'))
}

function hasText(value) {
  return typeof value === 'string' && value.trim().length > 0
}

function isTranslated(value, original) {
  return hasText(value) && value.trim() !== original?.trim()
}

const english = loadCatalog('catalog.en')
for (const locale of ['fr', 'de']) {
  const catalog = loadCatalog(`catalog-overlay.${locale}`)
  const expectedIDs = new Set(english.insects.map(specimen => specimen.id))
  const specimens = new Map(catalog.insects.map(specimen => [specimen.id, specimen]))
  if (catalog.language !== locale || specimens.size !== catalog.insects.length) {
    throw new Error(`${locale}: invalid language or duplicate specimen IDs`)
  }
  for (const id of [...specimens.keys(), ...Object.keys(catalog.guides)]) {
    if (!expectedIDs.has(id)) throw new Error(`${locale}: unknown specimen ${id}`)
  }
  const incomplete = english.insects.filter(original => {
    const specimen = specimens.get(original.id)
    const guide = catalog.guides[original.id]
    const originalGuide = english.guides[original.id]
    return !specimen || !guide
      || specimen.latin !== original.latin
      || specimen.order !== original.order
      || specimen.metamorphosis !== original.metamorphosis
      || ['name', 'epithet', 'summary', 'ecology', 'trivia', 'range', 'status']
        .some(field => hasText(original[field]) && !isTranslated(specimen[field], original[field]))
      || ['lifecycle', 'relatives'].some(field => specimen[field]?.length !== original[field]?.length
        || specimen[field]?.some(value => !hasText(value)))
      || specimen.facts?.length !== original.facts.length
      || specimen.facts.some(fact => !hasText(fact.key) || !hasText(fact.value)
        || original.facts.some(source => source.value === fact.value))
      || specimen.hotspots?.length !== original.hotspots.length
      || original.hotspots.some(source => {
        const hotspot = specimen.hotspots.find(part => part.id === source.id)
        return !hotspot || hotspot.anchor !== source.anchor
          || !hasText(hotspot.label) || !isTranslated(hotspot.note, source.note)
      })
      || ['motion', 'habitat'].some(field => originalGuide[field]
        && (!hasText(guide[field]?.title) || !isTranslated(guide[field]?.body, originalGuide[field].body)))
      || guide.lesson?.length !== originalGuide.lesson.length
      || guide.lesson.some(step => !hasText(step.title) || !hasText(step.body)
        || originalGuide.lesson.some(source => source.body === step.body)
        || (step.anchor && !specimen.hotspots.some(hotspot => hotspot.anchor === step.anchor)))
      || guide.quiz?.length !== originalGuide.quiz.length
      || guide.quiz.some(question => !hasText(question.question) || !hasText(question.explain)
        || originalGuide.quiz.some(source => source.question === question.question)
        || !Number.isInteger(question.answer)
        || !hasText(question.options?.[question.answer])
        || question.options.some(option => !hasText(option)))
  })
  console.log(`${locale}: ${expectedIDs.size - incomplete.length}/${expectedIDs.size} specimen and guide entries present`)
  if (incomplete.length) {
    console.error(`${locale}: missing or incomplete: ${incomplete.map(specimen => specimen.id).join(', ')}`)
    process.exitCode = 1
  }
}
