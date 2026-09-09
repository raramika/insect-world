import { createHash } from "node:crypto";
import { readFile } from "node:fs/promises";
import { Environment, SignedDataVerifier } from "@apple/app-store-server-library";

const aiProductIDs = new Set([
  "com.xinghebit.insectworld.ai.monthly",
  "com.xinghebit.insectworld.ai.yearly",
]);
const bundleID = "com.xinghebit.insectworld";

function paths(value) {
  return typeof value === "string"
    ? value.split(",").map((path) => path.trim()).filter(Boolean)
    : [];
}

function environments(value) {
  const requested = typeof value === "string" && value.trim() ? value : "production";
  return [...new Set(requested.split(",").map((item) => item.trim().toLowerCase()))];
}

export function entitlementConfiguration(env = process.env) {
  const mode = String(env.AI_ENTITLEMENT_MODE || "required").toLowerCase();
  if (mode === "disabled") return { enabled: false, ready: true, environments: [] };
  if (mode !== "required") return { enabled: true, ready: false, reason: "INVALID_ENTITLEMENT_MODE", environments: [] };

  const requestedEnvironments = environments(env.APPLE_TRANSACTION_ENVIRONMENTS);
  const certificatePaths = paths(env.APPLE_ROOT_CERTIFICATE_PATHS);
  const appAppleID = Number(env.APP_APPLE_ID);
  const reason = !certificatePaths.length
    ? "MISSING_ROOT_CERTIFICATES"
    : requestedEnvironments.some((environment) => !["sandbox", "production"].includes(environment))
      ? "INVALID_APPLE_ENVIRONMENT"
      : requestedEnvironments.includes("production") && (!Number.isSafeInteger(appAppleID) || appAppleID <= 0)
        ? "MISSING_APP_APPLE_ID"
        : null;

  return {
    enabled: true,
    ready: reason === null,
    reason,
    certificatePaths,
    appAppleID: Number.isSafeInteger(appAppleID) && appAppleID > 0 ? appAppleID : undefined,
    environments: requestedEnvironments,
  };
}

function appleEnvironment(name) {
  return name === "sandbox" ? Environment.SANDBOX : Environment.PRODUCTION;
}

function activeAITransaction(transaction) {
  const expirationDate = Number(transaction?.expiresDate);
  return aiProductIDs.has(transaction?.productId)
    && transaction?.revocationDate == null
    && Number.isFinite(expirationDate)
    && expirationDate > Date.now();
}

function subscriptionRateKey(transaction) {
  const source = String(transaction?.originalTransactionId || transaction?.transactionId || "");
  return source ? createHash("sha256").update(source).digest("hex") : null;
}

export async function createAppleEntitlementVerifier(env = process.env) {
  const configuration = entitlementConfiguration(env);
  if (!configuration.enabled) {
    return { configuration, async verify() { return { ok: true, rateKey: null }; } };
  }
  if (!configuration.ready) {
    return { configuration, async verify() { return { ok: false, error: "AI_ENTITLEMENT_NOT_READY" }; } };
  }

  let rootCertificates;
  try {
    rootCertificates = await Promise.all(configuration.certificatePaths.map((path) => readFile(path)));
  } catch {
    return {
      configuration: { ...configuration, ready: false, reason: "UNREADABLE_ROOT_CERTIFICATES" },
      async verify() { return { ok: false, error: "AI_ENTITLEMENT_NOT_READY" }; },
    };
  }

  const verifiers = configuration.environments.map((environment) => new SignedDataVerifier(
    rootCertificates,
    true,
    appleEnvironment(environment),
    bundleID,
    environment === "production" ? configuration.appAppleID : undefined,
  ));

  return {
    configuration,
    async verify(transactionJWS) {
      if (typeof transactionJWS !== "string" || transactionJWS.length < 100 || transactionJWS.length > 12_000) {
        return { ok: false, error: "AI_PRO_REQUIRED" };
      }
      for (const verifier of verifiers) {
        try {
          const transaction = await verifier.verifyAndDecodeTransaction(transactionJWS);
          if (activeAITransaction(transaction)) {
            return { ok: true, rateKey: subscriptionRateKey(transaction) };
          }
          return { ok: false, error: "AI_PRO_REQUIRED" };
        } catch {
          // Try the second configured environment without exposing verification details to callers.
        }
      }
      return { ok: false, error: "AI_PRO_REQUIRED" };
    },
  };
}
