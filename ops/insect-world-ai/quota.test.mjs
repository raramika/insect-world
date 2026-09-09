import assert from "node:assert/strict";
import { mkdtemp, readFile, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";
import { QuotaStore } from "./quota.mjs";

test("quota persists across service restarts and enforces hourly limits", async () => {
  const directory = await mkdtemp(join(tmpdir(), "insect-world-quota-"));
  const filePath = join(directory, "quota.json");
  let now = Date.UTC(2026, 7, 18, 10, 0);
  try {
    const first = await new QuotaStore({ filePath, now: () => now, hourlyLimit: 2, monthlyLimit: 5 }).init();
    assert.equal((await first.consume("subscription:abc")).allowed, true);
    assert.equal((await first.consume("subscription:abc")).allowed, true);
    assert.deepEqual(await first.consume("subscription:abc"), {
      allowed: false,
      reason: "HOURLY_RATE_LIMITED",
      retryAfterSeconds: 3600,
    });

    const restarted = await new QuotaStore({ filePath, now: () => now, hourlyLimit: 2, monthlyLimit: 5 }).init();
    assert.equal((await restarted.consume("subscription:abc")).allowed, false);
    now += 60 * 60 * 1000;
    assert.equal((await restarted.consume("subscription:abc")).monthlyRemaining, 2);
    assert.match(await readFile(filePath, "utf8"), /subscription:abc/);
  } finally {
    await rm(directory, { recursive: true, force: true });
  }
});

test("monthly quota remains enforced after the hourly window resets", async () => {
  const directory = await mkdtemp(join(tmpdir(), "insect-world-quota-"));
  const filePath = join(directory, "quota.json");
  let now = Date.UTC(2026, 7, 18, 10, 0);
  try {
    const quota = await new QuotaStore({ filePath, now: () => now, hourlyLimit: 10, monthlyLimit: 2 }).init();
    await quota.consume("subscription:def");
    now += 60 * 60 * 1000;
    await quota.consume("subscription:def");
    now += 60 * 60 * 1000;
    assert.deepEqual(await quota.consume("subscription:def"), {
      allowed: false,
      reason: "MONTHLY_QUOTA_EXCEEDED",
      retryAfterSeconds: 1_166_400,
    });
  } finally {
    await rm(directory, { recursive: true, force: true });
  }
});
