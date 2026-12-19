# Render Backend Deployment

- Deploy the TypeScript API as a web service and the scheduler/outbox worker as a separately monitored background worker.
- Configure build/start commands from backend package scripts after Foundation; install production dependencies only in production.
- Inject `DATABASE_URL`, Firebase Admin credential reference/config, Brevo key/sender, allowed CORS origins, file storage settings, and required evidence upload limits from Render secret/environment settings.
- Inject `CATALOGS_JSON` with the environment's explicit catalog keys and labels. The API fails production configuration validation when the catalog object is absent or malformed; empty catalogs are allowed when the corresponding options are not launched.
- BIZ-16 remains open: leave `JOB_EDITABLE_STATUSES` unset until the business owner approves lifecycle edit states; Job PATCH remains disabled in production while unset.
- BIZ-09 remains open: set `RECOMMENDATION_LOCATION_MATCH_MODE` only after location normalization is selected. Without it, recommendations that use a Candidate location preference return `SERVICE_NOT_CONFIGURED`.
- Set production `EVIDENCE_MAX_FILES` and `EVIDENCE_MAX_BYTES` only after the policy owner selects values. The service fails closed if absent.
- Configure health check to `/api/health`; monitor readiness separately at `/api/v1/health/ready` and alert on worker heartbeat/outbox backlog.
- Set `TRUST_PROXY_HOPS` to the exact number of trusted proxy hops in front of the service so OTP IP throttling receives the client address. Keep it at `0` for direct/local access; never trust a larger hop count than the hosting network provides.
- Apply migrations as a controlled pre-deploy/release step; do not run competing schema migration from every API replica.
- Configure the Flutter release API origin to the deployed HTTPS URL. Never use `localhost` in release configuration.
- Validate logs are redacted and use HTTPS before exposing production traffic.
