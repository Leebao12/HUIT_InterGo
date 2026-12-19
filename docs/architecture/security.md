# Security Architecture

## Identity and authorization

- Verify Firebase ID tokens using Firebase Admin SDK; never trust client-supplied role, UID, company ownership or status.
- Resolve the Firebase UID to the PostgreSQL User. Enforce ACTIVE state, role, ownership, record state and capability on every REST request and Socket.IO action.
- Deny unspecified Admin capabilities by default. Case-based Chat access requires case, reason, explicit permission and audit.
- Lock/unlock, transfer, moderation and permission mutations revoke/revalidate sessions and realtime memberships as specified by the baseline.

## API protections

- TLS in deployment; strict CORS allow-list, JSON/content-type/body-size limits, request validation, parameterized SQL through Prisma and rate limits.
- OTP: six digits, five-minute expiry, five wrong attempts, 60-second resend gap, at most three requests/hour/email, previous challenge invalidated, plus configurable IP throttling.
- Apply and retry-sensitive create operations use idempotency keys and database uniqueness.
- Avoid account enumeration in password-reset responses. OTPs are stored hashed, compared safely and excluded from logs.

## File security

- Private Firebase Storage objects with opaque backend-generated paths and no public ACL.
- Validate authenticated role and relationship on every upload, download, replacement and deletion.
- Candidate reads of Company logo/cover are authorized through a public eligible Company/Job profile; Recruiter contact details and tax code are not returned in that view.
- Enforce MIME/content inspection, PDF-only CV and 5 MB baseline limit; quarantine/scan hooks can be added without changing business rules.
- Report evidence limits are a business OPEN item: development defaults are configurable; production fails closed unless explicit limits are supplied.
- Stream files through the backend and avoid exposing raw object paths. Do not store file bytes in database rows.

## Data and audit

- Exclude credentials and unrelated security settings from Application snapshots.
- Restrict database roles: runtime cannot rewrite audit/history rows; migration owner is separate.
- Audit security-sensitive actions with actor, target, action, reason/case where relevant, timestamp and safe metadata.
- No automatic hard delete or retention claim until policy BIZ-01/BIZ-05 is resolved.

## Secrets and response hygiene

Use environment/secret-manager injection for Firebase service credentials, Brevo key, DB URL and signing/config secrets. Never commit real `.env` files. Error messages are safe and stable; provider stack traces and secrets remain server-side.
