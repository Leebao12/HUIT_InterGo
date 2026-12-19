# InternGo Demo Script

Use staging with synthetic records only. Demo accounts are provisioned securely and their credentials are distributed outside this repository; see `docs/demo-accounts.md`.

1. Sign in as Candidate; inspect profile and required completeness fields.
2. Search and filter eligible Jobs; view recommendation explanations without a score.
3. Save a Job, then apply with a CV/profile selection and view the immutable submitted snapshot.
4. Sign in as Recruiter; show the Application inbox, then explicitly open the Application detail and observe REVIEWING.
5. Schedule an Interview; as Candidate, confirm or request a reschedule; as Recruiter, complete it and submit the five-dimension Evaluation.
6. Show Chat history and a persisted message; verify read-only behavior when the Application/Job requires it.
7. Submit a Job report as Candidate; as Admin, review and resolve with a required moderation action.
8. Demonstrate authorized Company transfer or Recruiter lock in a controlled staging dataset and show access revocation/audit.

Avoid displaying credentials, raw report identity/evidence to Recruiters, or private files in logs/screenshares. If a third-party integration is unavailable, disclose it and continue with the flow that does not depend on it.
