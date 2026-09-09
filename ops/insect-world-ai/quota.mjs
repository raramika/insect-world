import { mkdir, readFile, rename, writeFile } from "node:fs/promises";
import { dirname } from "node:path";

const HOUR_MS = 60 * 60 * 1000;

export class QuotaStore {
  constructor({
    filePath,
    now = () => Date.now(),
    hourlyLimit = 20,
    monthlyLimit = 600,
  }) {
    this.filePath = filePath;
    this.now = now;
    this.hourlyLimit = hourlyLimit;
    this.monthlyLimit = monthlyLimit;
    this.records = new Map();
    this.writeChain = Promise.resolve();
  }

  async init() {
    try {
      const saved = JSON.parse(await readFile(this.filePath, "utf8"));
      for (const [key, value] of Object.entries(saved?.records ?? {})) {
        if (value && typeof value === "object") this.records.set(key, value);
      }
    } catch (error) {
      if (error?.code !== "ENOENT") throw error;
    }
    return this;
  }

  async consume(key) {
    const now = this.now();
    const month = new Date(now).toISOString().slice(0, 7);
    const existing = this.records.get(key);
    const record = existing?.month === month
      ? { ...existing }
      : { month, monthCount: 0, windowStartedAt: now, windowCount: 0 };

    if (now - record.windowStartedAt >= HOUR_MS) {
      record.windowStartedAt = now;
      record.windowCount = 0;
    }

    if (record.monthCount >= this.monthlyLimit) {
      return { allowed: false, reason: "MONTHLY_QUOTA_EXCEEDED", retryAfterSeconds: secondsUntilNextMonth(now) };
    }
    if (record.windowCount >= this.hourlyLimit) {
      return {
        allowed: false,
        reason: "HOURLY_RATE_LIMITED",
        retryAfterSeconds: Math.max(1, Math.ceil((record.windowStartedAt + HOUR_MS - now) / 1000)),
      };
    }

    record.monthCount += 1;
    record.windowCount += 1;
    this.records.set(key, record);
    await this.persist();
    return {
      allowed: true,
      monthlyRemaining: Math.max(0, this.monthlyLimit - record.monthCount),
      hourlyRemaining: Math.max(0, this.hourlyLimit - record.windowCount),
    };
  }

  async persist() {
    const snapshot = JSON.stringify({ version: 1, records: Object.fromEntries(this.records) });
    this.writeChain = this.writeChain.then(async () => {
      await mkdir(dirname(this.filePath), { recursive: true });
      const temporaryPath = `${this.filePath}.${process.pid}.tmp`;
      await writeFile(temporaryPath, `${snapshot}\n`, { encoding: "utf8", mode: 0o600 });
      await rename(temporaryPath, this.filePath);
    });
    return this.writeChain;
  }
}

function secondsUntilNextMonth(now) {
  const date = new Date(now);
  const next = new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth() + 1, 1));
  return Math.max(1, Math.ceil((next.getTime() - now) / 1000));
}
