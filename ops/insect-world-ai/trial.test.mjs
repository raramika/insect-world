import assert from "node:assert/strict";
import { mkdtemp, readFile, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";
import { isTrialID, TrialStore } from "./trial.mjs";

const idA = "6f1c2a7e-3b4d-4e5f-8a9b-0c1d2e3f4a5b";
const idB = "0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d";

async function withStore(options, body) {
  const directory = await mkdtemp(join(tmpdir(), "insect-world-trial-"));
  const filePath = join(directory, "trial.json");
  try {
    await body(filePath, () => new TrialStore({ filePath, ...options }).init());
  } finally {
    await rm(directory, { recursive: true, force: true });
  }
}

test("trial IDs must be UUIDs", () => {
  assert.equal(isTrialID(idA), true);
  assert.equal(isTrialID("not-a-uuid"), false);
  assert.equal(isTrialID(undefined), false);
});

test("each install gets a lifetime allowance that survives restarts", async () => {
  await withStore({ perInstallLimit: 2 }, async (filePath, open) => {
    const store = await open();
    assert.equal((await store.consume(idA, "1.1.1.1")).trialRemaining, 1);
    assert.equal((await store.consume(idA, "1.1.1.1")).trialRemaining, 0);
    const restarted = await open();
    assert.deepEqual(await restarted.consume(idA, "1.1.1.1"), {
      allowed: false, reason: "AI_TRIAL_EXHAUSTED", trialRemaining: 0,
    });
    assert.equal((await restarted.consume(idB, "1.1.1.1")).allowed, true);
    const saved = await readFile(filePath, "utf8");
    assert.doesNotMatch(saved, new RegExp(idA));
    assert.doesNotMatch(saved, /1\.1\.1\.1/);
  });
});

test("per-IP and global daily caps reset on the next UTC day", async () => {
  let now = Date.UTC(2026, 10, 14, 23, 0);
  await withStore({ now: () => now, perInstallLimit: 5, perIPDailyLimit: 1, globalDailyLimit: 2 }, async (_, open) => {
    const store = await open();
    assert.equal((await store.consume(idA, "1.1.1.1")).allowed, true);
    assert.deepEqual(await store.consume(idB, "1.1.1.1"), {
      allowed: false, reason: "AI_TRIAL_BUSY", retryAfterSeconds: 3600,
    });
    assert.equal((await store.consume(idB, "2.2.2.2")).allowed, true);
    assert.equal((await store.consume(idB, "3.3.3.3")).reason, "AI_TRIAL_BUSY");
    now += 60 * 60 * 1000;
    assert.equal((await store.consume(idB, "1.1.1.1")).allowed, true);
  });
});

test("released answers are given back", async () => {
  await withStore({ perInstallLimit: 1, perIPDailyLimit: 1, globalDailyLimit: 1 }, async (_, open) => {
    const store = await open();
    const first = await store.consume(idA, "1.1.1.1");
    await store.release(first.ticket);
    const retried = await store.consume(idA, "1.1.1.1");
    assert.equal(retried.allowed, true);
    assert.equal(retried.trialRemaining, 0);
  });
});
