import { createHash } from "node:crypto";
import { mkdir, readFile, rename, writeFile } from "node:fs/promises";
import { dirname } from "node:path";

const TRIAL_ID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function isTrialID(value) {
  return typeof value === "string" && TRIAL_ID_PATTERN.test(value);
}

function digest(value) {
  return createHash("sha256").update(String(value)).digest("hex");
}

/**
 * Free online-AI trial for users without AI Pro.
 *
 * - Each anonymous install ID (a random UUID the app keeps in its Keychain) gets
 *   `perInstallLimit` answers for its lifetime.
 * - Each client IP may spend at most `perIPDailyLimit` trial answers per UTC day, so
 *   scripting fresh install IDs from one address stops quickly.
 * - All trial traffic together is capped at `globalDailyLimit` per UTC day, which bounds
 *   the worst-case DeepSeek cost of abuse.
 *
 * Only SHA-256 digests of install IDs and IPs are stored.
 */
export class TrialStore {
  constructor({
    filePath,
    now = () => Date.now(),
    perInstallLimit = 5,
    perIPDailyLimit = 30,
    globalDailyLimit = 500,
  }) {
    this.filePath = filePath;
    this.now = now;
    this.perInstallLimit = perInstallLimit;
    this.perIPDailyLimit = perIPDailyLimit;
    this.globalDailyLimit = globalDailyLimit;
    this.installs = new Map();
    this.day = null;
    this.ipCounts = new Map();
    this.globalCount = 0;
    this.writeChain = Promise.resolve();
  }

  async init() {
    try {
      const saved = JSON.parse(await readFile(this.filePath, "utf8"));
      for (const [key, value] of Object.entries(saved?.installs ?? {})) {
        if (Number.isSafeInteger(value) && value >= 0) this.installs.set(key, value);
      }
      if (typeof saved?.day === "string") {
        this.day = saved.day;
        this.globalCount = Number.isSafeInteger(saved.globalCount) ? saved.globalCount : 0;
        for (const [key, value] of Object.entries(saved?.ipCounts ?? {})) {
          if (Number.isSafeInteger(value) && value >= 0) this.ipCounts.set(key, value);
        }
      }
    } catch (error) {
      if (error?.code !== "ENOENT") throw error;
    }
    return this;
  }

  rollDay() {
    const today = new Date(this.now()).toISOString().slice(0, 10);
    if (this.day !== today) {
      this.day = today;
      this.ipCounts = new Map();
      this.globalCount = 0;
    }
  }

  /** Reserves one trial answer. Call `release` with the returned ticket if the answer fails. */
  async consume(trialID, ip) {
    this.rollDay();
    const installKey = digest(`install:${trialID}`);
    const ipKey = digest(`ip:${ip}`);
    const used = this.installs.get(installKey) ?? 0;

    if (used >= this.perInstallLimit) {
      return { allowed: false, reason: "AI_TRIAL_EXHAUSTED", trialRemaining: 0 };
    }
    if ((this.ipCounts.get(ipKey) ?? 0) >= this.perIPDailyLimit || this.globalCount >= this.globalDailyLimit) {
      return { allowed: false, reason: "AI_TRIAL_BUSY", retryAfterSeconds: secondsUntilNextUTCDay(this.now()) };
    }

    this.installs.set(installKey, used + 1);
    this.ipCounts.set(ipKey, (this.ipCounts.get(ipKey) ?? 0) + 1);
    this.globalCount += 1;
    await this.persist();
    return {
      allowed: true,
      trialRemaining: this.perInstallLimit - used - 1,
      ticket: { installKey, ipKey, day: this.day },
    };
  }

  /** Gives a reserved answer back (e.g. DeepSeek failed), so a failed request costs no trial. */
  async release(ticket) {
    const used = this.installs.get(ticket.installKey) ?? 0;
    if (used > 0) this.installs.set(ticket.installKey, used - 1);
    if (ticket.day === this.day) {
      const ipUsed = this.ipCounts.get(ticket.ipKey) ?? 0;
      if (ipUsed > 0) this.ipCounts.set(ticket.ipKey, ipUsed - 1);
      if (this.globalCount > 0) this.globalCount -= 1;
    }
    await this.persist();
  }

  async persist() {
    const snapshot = JSON.stringify({
      version: 1,
      installs: Object.fromEntries(this.installs),
      day: this.day,
      ipCounts: Object.fromEntries(this.ipCounts),
      globalCount: this.globalCount,
    });
    this.writeChain = this.writeChain.then(async () => {
      await mkdir(dirname(this.filePath), { recursive: true });
      const temporaryPath = `${this.filePath}.${process.pid}.tmp`;
      await writeFile(temporaryPath, `${snapshot}\n`, { encoding: "utf8", mode: 0o600 });
      await rename(temporaryPath, this.filePath);
    });
    return this.writeChain;
  }
}

function secondsUntilNextUTCDay(now) {
  const date = new Date(now);
  const next = Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate() + 1);
  return Math.max(1, Math.ceil((next - now) / 1000));
}
