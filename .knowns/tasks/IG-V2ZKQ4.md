---
id: IG-V2ZKQ4
title: Prepare repository for Northflank deployment
status: done
priority: high
labels:
  - deployment
  - northflank
createdAt: '2026-11-23T13:23:39.671Z'
updatedAt: '2026-11-23T13:40:49.447Z'
completedAt: '2026-11-23T13:40:49.164Z'
timeSpent: 1019
assignee: '@me'
spec: specs/2026-11-23/migrate-api-hosting-to-northflank
---
# Prepare repository for Northflank deployment

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Prepare repository-side deployment configuration and operator documentation for the Northflank migration. Work on branch deloy/BE. Keep Render as the current endpoint until Northflank is provisioned and verified. The account plan/budget must be confirmed before a paid upgrade or billable resource; secret values remain external to Git.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 The guide lists all required runtime variables and Firebase secret-file path without storing any secret values.
- [x] #2 README and runbook distinguish the future Northflank target from the Render service, whose retirement is gated on Northflank verification.
- [x] #3 The mobile production example uses a clear Northflank hostname placeholder and explains that the real URL is applied after Northflank provisions it.
- [x] #4 The legacy Render manifest is clearly marked as legacy/rollback material rather than the new active deployment configuration.
- [x] #5 The guide specifies the Git/Docker build settings, main auto-deploy, public port and health checks, one instance, and the account plan/quota gate; do not enable Pay as you go before the user confirms a monthly spend ceiling.
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
1. Add an operator guide for the Northflank project and combined service: GitHub repo, root build context, backend/Dockerfile, main branch auto deploy, port, health checks, and one instance.
2. Document the runtime environment and Firebase secret-file inputs by name, preserve Supabase/Firebase/Brevo integrations, and record the plan/budget gate without exposing credentials.
3. Update README and deployment runbook to show Northflank as a pending target, Render as current/rollback, the endpoint replacement steps, and the old APK consequence.
4. Replace provider-specific placeholders in checked-in examples with Northflank placeholders; leave the actual hostname and ignored production credentials out of Git until provisioned.
5. Mark the Render manifest as legacy/rollback and validate the Known spec/task/docs and the reviewed diff. Skip application tests because this task changes deployment documentation and examples only.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Budget review on 2026-11-23: the account-specific Developer Sandbox quota is already used by existing project resources, while public plan pages and the team quota view differ on project count. Pay as you go is usage billed; current public pricing lists nf-compute-50 at $12/month if continuously running, and billing thresholds cannot enforce a $20 ceiling. User chose to revisit budget/plan but did not confirm a paid spend ceiling. Do not change billing or provision billable resources pending that confirmation.

Spec Decision Compliance: D1=pass, D2=pass, D3=pass, D4=pass, D5=pass
System Decision Impact: none — repository docs/examples prepare a pending deployment and do not change the running host or Northflank billing/resources.
D4 review note: The docs record the plan/quota gate and the pending user-approved spend ceiling.
<!-- SECTION:NOTES:END -->

