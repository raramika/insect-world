module.exports = {
  apps: [
    {
      name: "insect-world-ai",
      script: "/www/server/insect-world-ai/server.mjs",
      cwd: "/www/server/insect-world-ai",
      instances: 1,
      autorestart: true,
      max_restarts: 10,
      env: {
        HOST: "127.0.0.1",
        PORT: "3017",
        DEEPSEEK_KEY_FILE: "/www/server/insect-world-ai/deepseek.key",
        AI_CATALOG_FILE: "/www/server/insect-world-ai/catalog.json",
        AI_QUOTA_FILE: "/www/server/insect-world-ai/quota.json",
        AI_HOURLY_LIMIT: "20",
        AI_MONTHLY_LIMIT: "600",
        AI_ENTITLEMENT_MODE: "required",
        APPLE_TRANSACTION_ENVIRONMENTS: "production,sandbox",
        APP_APPLE_ID: "6802111841",
        APPLE_ROOT_CERTIFICATE_PATHS: "/www/server/insect-world-ai/certificates/AppleRootCA-G2.cer,/www/server/insect-world-ai/certificates/AppleRootCA-G3.cer,/www/server/insect-world-ai/certificates/AppleComputerRootCertificate.cer,/www/server/insect-world-ai/certificates/AppleIncRootCertificate.cer",
      },
    },
  ],
};
