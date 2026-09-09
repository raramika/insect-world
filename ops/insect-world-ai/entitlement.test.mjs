import assert from "node:assert/strict";
import test from "node:test";
import { createAppleEntitlementVerifier, entitlementConfiguration } from "./entitlement.mjs";

test("entitlement verification fails closed until Apple configuration is present", async () => {
  const verifier = await createAppleEntitlementVerifier({ AI_ENTITLEMENT_MODE: "required" });

  assert.equal(verifier.configuration.ready, false);
  assert.equal(verifier.configuration.reason, "MISSING_ROOT_CERTIFICATES");
  assert.deepEqual(await verifier.verify("not-a-transaction"), { ok: false, error: "AI_ENTITLEMENT_NOT_READY" });
});

test("production verification requires the App Store Apple ID", () => {
  const configuration = entitlementConfiguration({
    AI_ENTITLEMENT_MODE: "required",
    APPLE_ROOT_CERTIFICATE_PATHS: "/secure/apple-root.cer",
    APPLE_TRANSACTION_ENVIRONMENTS: "production",
  });

  assert.equal(configuration.ready, false);
  assert.equal(configuration.reason, "MISSING_APP_APPLE_ID");
});

test("sandbox verification can be configured before App Store production release", () => {
  const configuration = entitlementConfiguration({
    AI_ENTITLEMENT_MODE: "required",
    APPLE_ROOT_CERTIFICATE_PATHS: "/secure/apple-root.cer",
    APPLE_TRANSACTION_ENVIRONMENTS: "sandbox",
  });

  assert.equal(configuration.ready, true);
  assert.equal(configuration.appAppleID, undefined);
});
