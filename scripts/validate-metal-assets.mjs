import { readFile, readdir } from "node:fs/promises";
import { join } from "node:path";

class Reader {
  constructor(data, file) {
    this.data = data;
    this.file = file;
    this.offset = 0;
  }

  bytes(count) {
    if (count < 0 || this.offset + count > this.data.length) throw new Error(`${this.file}: truncated data`);
    const start = this.offset;
    this.offset += count;
    return this.data.subarray(start, this.offset);
  }

  stringBytes(count) { return this.bytes(count).toString("utf8"); }
  string() { return this.stringBytes(this.u16()); }
  u8() { return this.bytes(1).readUInt8(0); }
  u16() { return this.bytes(2).readUInt16LE(0); }
  u32() { return this.bytes(4).readUInt32LE(0); }
  f32() { return this.bytes(4).readFloatLE(0); }
}

const directory = process.argv[2] ?? "ios/InsectWorld/Resources/MetalAssets";
const entries = await readdir(directory);
const files = entries.filter((file) => file.endsWith(".iwm")).sort();
const readCatalog = async (file) => JSON.parse(await readFile(join(directory, file), "utf8"));
const ids = (catalog) => catalog.insects.map(({ id }) => id).sort();
const canonical = ids(await readCatalog("catalog.zh.json"));
if (!canonical.length || new Set(canonical).size !== canonical.length) {
  throw new Error("Canonical catalog is empty or contains duplicate species IDs");
}
const assertSameIDs = (actual, label) => {
  if (JSON.stringify(actual) !== JSON.stringify(canonical)) {
    throw new Error(`${label}: species IDs differ from the canonical catalog`);
  }
};
assertSameIDs(files.map((file) => file.slice(0, -4)).sort(), "Metal models");
for (const file of entries.filter((file) => /^catalog\..+\.json$/.test(file))) {
  const catalog = await readCatalog(file);
  assertSameIDs(ids(catalog), file);
  assertSameIDs(Object.keys(catalog.guides).sort(), `${file} guides`);
}

for (const file of files) {
  const data = await readFile(join(directory, file));
  const reader = new Reader(data, file);
  if (reader.stringBytes(4) !== "IWMT") throw new Error(`${file}: invalid magic`);
  if (reader.u16() !== 1) throw new Error(`${file}: unsupported version`);
  const partCount = reader.u16();
  const anchorCount = reader.u16();
  reader.u16();
  reader.f32();
  reader.f32();
  for (let part = 0; part < partCount; part += 1) {
    reader.string();
    reader.u8();
    reader.u8();
    reader.u16();
    for (let value = 0; value < 13; value += 1) reader.f32();
    const vertexCount = reader.u32();
    const indexCount = reader.u32();
    reader.bytes(vertexCount * 24);
    for (let index = 0; index < indexCount; index += 1) {
      if (reader.u32() >= vertexCount) throw new Error(`${file}: part ${part} has an out-of-range index`);
    }
  }
  for (let anchor = 0; anchor < anchorCount; anchor += 1) {
    reader.string();
    reader.f32();
    reader.f32();
    reader.f32();
  }
  if (reader.offset !== data.length) throw new Error(`${file}: trailing or truncated data`);
}

console.log(`Validated ${files.length} Metal assets and all index bounds`);
