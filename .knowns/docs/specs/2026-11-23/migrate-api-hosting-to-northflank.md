---
id: doc-949e4f25928256c6b51c733b8cbc6717
title: Migrate API Hosting to Northflank
description: Specification for moving the InternGo API/Socket.IO service from Render to Northflank.
createdAt: '2026-11-23T13:12:07.624Z'
updatedAt: '2026-11-23T13:42:11.701Z'
tags:
  - spec
  - deployment
  - northflank
  - draft
  - review-required
---

## Overview

Move the InternGo Node.js API and Socket.IO service from Render to Northflank. Keep PostgreSQL and private file storage on the existing Supabase project, and retain Firebase Auth/FCM and Brevo email. Cut over the API endpoint as soon as the Northflank deployment is ready; older installed APKs may continue calling the retired Render URL and fail until users install the new release.

## Locked Decisions

- D1: Move only the backend API/Socket.IO service; keep the existing Supabase PostgreSQL database and private Storage bucket.
- D2: Cut over to the Northflank endpoint immediately after it is ready. Existing APKs may stop connecting because they contain the Render URL; update the production mobile configuration and distribute a new signed APK/AAB.
- D3: Automatically build and deploy on pushes to `main`.
- D4: (updated 2026-11-23) Revisit the Northflank plan and budget so a separate Asia Southeast project can be used. The earlier Sandbox-only USD 20/month ceiling is under review. This does not authorize a plan upgrade, payment method, or billable provisioning; obtain explicit confirmation of the monthly spend limit before any paid change.
- D5: Create the Northflank project in Asia Southeast/Singapore, matching the existing Render service region.

## System Decision Impact

- Impact: draft new
- Decision: Northflank becomes the production API host while Supabase remains the system of record.
- Acceptance gate: Northflank service is live, required health checks pass, the mobile release points to its public endpoint, and resource usage stays within a user-confirmed monthly limit.

## Requirements

### Functional Requirements

- FR-1: Northflank builds the backend from the repository root using `backend/Dockerfile` and deploys commits from `main`.
- FR-2: The service publicly exposes HTTP on container port `10000` and configures health checks for `/api/health` and `/api/v1/health/ready`.
- FR-3: The service receives all required production runtime variables and the Firebase Admin JSON secret file through Northflank-managed secrets; no secret is committed to Git or pasted into chat.
- FR-4: The backend continues using the existing Supabase database and private Storage bucket. No database migration, reset, seed, or storage migration is part of this hosting change.
- FR-5: Update `CORS_ORIGINS` for the Northflank public hostname. `OTP_BASE_URL` currently appears only in the legacy Render manifest and is not read by the backend; do not rely on it or configure it as an active migration requirement.
- FR-6: The production mobile API base URL and deployment documentation identify Northflank after the new hostname is known.
- FR-7: Keep one running API instance because the scheduler/runner runs in the API process; do not add a second worker, Redis, or a second scheduler instance as part of this change.

### Non-Functional Requirements

- NFR-1: Review Northflank Sandbox vs Pay as you go before creating the Singapore project or service. Northflank's current public pricing lists `nf-compute-50` (0.5 vCPU, 1 GB RAM) at USD 12/month when continuously running; builds, egress, and other resources can add cost. Pay as you go is billed by usage and does not provide a hard USD 20/month cap. Do not enable paid usage until the user confirms a monthly limit.
- NFR-2: Preserve TLS certificate and hostname verification for Supabase PostgreSQL connections.
- NFR-3: Do not interrupt existing service traffic until Northflank readiness is verified; then apply the requested immediate endpoint cutover. Existing APKs with the Render base URL may fail after Render is retired.

## Acceptance Criteria

- [ ] AC-1: The plan and budget for an Asia Southeast/Singapore project and API service are explicitly confirmed; do not create billable resources before that confirmation.
- [ ] AC-2: The service builds from the repository root and `backend/Dockerfile`, tracks `main`, exposes port `10000`, and runs exactly one API instance.
- [ ] AC-3: A push to `main` automatically triggers a build and deployment.
- [ ] AC-4: Northflank runtime secrets/variables match the required values from the existing deployment, including the Firebase Admin secret file; no secret appears in repository files.
- [ ] AC-5: `/api/health` and `/api/v1/health/ready` return success on the Northflank public endpoint, and the readiness check confirms the existing Supabase connection and runner are ready.
- [ ] AC-6: Public catalogs/jobs and authenticated `/api/v1/me` are verified against Northflank without changing or reseeding existing Supabase data.
- [ ] AC-7: `CORS_ORIGINS` and the production mobile API base URL use the Northflank hostname.
- [ ] AC-8: A signed production APK/AAB is built with the Northflank URL and its compiled artifact is checked for that URL.
- [ ] AC-9: README and deployment runbook describe Northflank as the active host, the auto-deploy behavior, the confirmed cost limit, and the old-APK endpoint consequence.

## Scenarios

### Scenario 1: Northflank service starts and is ready

- **Given** Northflank has the repository, runtime variables, secrets, and a public port configured
- **When** the service builds and starts from `main`
- **Then** health and readiness pass against the public endpoint and the existing Supabase-backed data is served

### Scenario 2: New commit reaches main

- **Given** the Northflank service is tracking `main` with CI and CD enabled
- **When** a new commit is pushed to `main`
- **Then** Northflank automatically builds and deploys the commit

### Scenario 3: Required secret is missing

- **Given** a required database, Storage, Firebase, Brevo, or OTP secret is missing or invalid
- **When** the service starts or runs readiness checks
- **Then** deployment is not considered complete and the Render service is not retired

### Scenario 4: An older APK is still installed

- **Given** an APK embeds the Render URL
- **When** Render is retired after cutover
- **Then** that APK may fail to connect, while a newly built APK using the Northflank URL can reach the API

## Technical Notes

- Existing deployment configuration: `deployment/render-free.yaml`; backend image: `backend/Dockerfile`; server configuration: `.env.example`; operational guidance: `docs/deployment/server-release.md`.
- The current Dockerfile exposes port `10000`; the server binds to `0.0.0.0`. The in-process scheduler requires one instance.
- Render's latest documented source is `main`, but the runbook also contains historical deployment details. Confirm the deployed commit in the Northflank service after setup.
- The current Render readiness URL returned HTTP 404 during the initial migration check on 2026-11-23. Confirm the correct live route and current Render status before retiring it.
- Northflank's combined service supports Git builds, runtime variables, secret files, public ports, and health checks. Enable and verify CI/CD for automatic deployment from `main`.
- Project regions cannot be changed after creation. Use Northflank's public hostname assigned to the port, then update runtime CORS and mobile configuration.
- The Northflank account-specific plan and quota review on 2026-11-23 is recorded in task `IG-V2ZKQ4`; public plan pages and the team quota page differed on the free project count.

## Task Generation

- Task Prefix: IG

## Task Links

- @task-IG-V2ZKQ4 — Prepare repository for Northflank deployment

## Open Questions

- [ ] What monthly spend ceiling should be used if Sandbox cannot host the separate Singapore project and Pay as you go is required? Pay as you go is usage-billed; Northflank's billing thresholds do not provide a hard cap at USD 20.
- [ ] Which exact public hostname will Northflank assign? It is available only after the service is created.
- [ ] Required secrets are not stored in Git. They must be entered directly in Northflank from the existing secure source; no secret values should be sent through chat.
- [ ] If the selected plan cannot run the service within the confirmed spend ceiling, stop before enabling paid usage and revisit the resource plan.
