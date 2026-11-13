# Paid AI entitlement deployment

`/api/ai/ask` must remain fail-closed unless the following service-only configuration is present. Do not put these values in the iOS app or source control.

```ini
AI_ENTITLEMENT_MODE=required
APPLE_TRANSACTION_ENVIRONMENTS=production,sandbox
APP_APPLE_ID=<App Store Connect numeric Apple ID>
APPLE_ROOT_CERTIFICATE_PATHS=/www/server/insect-world-ai/certificates/AppleRootCA-G2.cer,/www/server/insect-world-ai/certificates/AppleRootCA-G3.cer,/www/server/insect-world-ai/certificates/AppleComputerRootCertificate.cer,/www/server/insect-world-ai/certificates/AppleIncRootCertificate.cer
```

The root certificates must be downloaded from Apple's PKI site and stored with restrictive permissions. `APP_APPLE_ID` is required for Production verification; Sandbox may be enabled on its own while testing. Install dependencies with `npm ci --omit=dev`, restart the existing PM2 process only after `/api/ai/health` reports `entitlement: "ready"`, and exercise a real sandbox subscription before enabling the production environment.

Deploy `server.mjs` together with its sibling modules (`catalog.mjs`, `entitlement.mjs`, `quota.mjs`, `trial.mjs`). The service ships with `catalog.json`, generated from the app's English catalog by `node scripts/export-ai-catalog.mjs`. The app sends only `speciesID`, the question, language, and the Apple transaction JWS; the server resolves the species record from this canonical file. Regenerate and deploy the catalog whenever the app catalog changes.

Quota defaults are 20 requests per subscription per hour and 600 requests per UTC calendar month. Override them only through service environment variables:

```ini
AI_HOURLY_LIMIT=20
AI_MONTHLY_LIMIT=600
AI_QUOTA_FILE=/www/server/insect-world-ai/quota.json
```

Users without AI Pro get a free trial: each anonymous install ID (a random UUID the app keeps in its Keychain and sends as `trialID` instead of a transaction) gets a lifetime allowance, capped further per client IP and across all trial traffic per UTC day. A DeepSeek failure gives the reserved trial answer back. Deploy this server **before** releasing an app build that sends `trialID`. `AI_TRIAL_LIMIT=0` switches the trial off (the app then shows the upgrade prompt).

```ini
AI_TRIAL_LIMIT=5
AI_TRIAL_IP_DAILY_LIMIT=30
AI_TRIAL_GLOBAL_DAILY_LIMIT=500
AI_TRIAL_FILE=/www/server/insect-world-ai/trial.json
```

The quota and trial files contain only hashed keys (subscriptions, install IDs, IPs) and must stay outside source control with restrictive permissions. `/api/ai/health` reports the loaded catalog version and active limits; use that endpoint as the deployment smoke test before restarting PM2.
