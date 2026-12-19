# Business Acceptance Cases

| ID | Given | When | Expected |
| --- | --- | --- | --- |
| AUTH-01 | Candidate/Recruiter selects role before sign-up | Account created | Exactly one immutable role; API resolves role from DB, not client claims. |
| AUTH-02 | Reset OTP is requested | Wrong code is entered five times or five minutes pass | Challenge cannot complete; throttles and resend gap apply. |
| AUTH-03 | Password reset succeeds | Existing session attempts access | Refresh sessions revoked; user must sign in again. |
| PROF-01 | Candidate has contact, ≥1 Education and ≥1 Skill | Profile completeness is queried | Complete predicate true; no percentage is implied by backend contract. |
| FILE-01 | Candidate uploads a valid PDF ≤5 MB | CV is replaced/fetched by unauthorized user | Candidate may access own current CV; unrelated user is denied. |
| JOB-01 | Draft Job missing any required publish field or Skill | Recruiter publishes | Publish is rejected with field/rule errors. |
| JOB-02 | ACTIVE/PAUSED Job reaches deadline | Scheduler runs | EXPIRED once; cannot resume or extend; prior Applications persist. |
| JOB-03 | Job is HIDDEN or Recruiter locked | Candidate explores or applies | Hidden/invalid Job is not public and rejects new Job actions. |
| APP-01 | Candidate has not applied and Job is eligible | Candidate submits with CV/profile choice | One Application, immutable profile+PDF snapshot, history and notification event commit atomically. |
| APP-02 | SUBMITTED Application is listed/prefetched | Recruiter opens detail explicitly | Only explicit detail open changes status to REVIEWING. |
| APP-03 | Candidate withdrew once | Candidate applies again to same Job | Rejected due permanent Candidate+Job uniqueness. |
| INT-01 | Candidate and Recruiter each have active Interviews | New overlapping time is proposed | Conflict rejected; non-overlapping/touching half-open endpoints accepted. |
| INT-02 | Candidate requests reschedule | Recruiter has not resolved by old start | Original slot held until system cancellation at scheduled start. |
| INT-03 | CONFIRMED Interview passes end time | Scheduler runs | Interview remains CONFIRMED and is displayed overdue. |
| INT-04 | Interview is NOT_HELD | Recruiter attempts Evaluation | Evaluation denied; Application remains INTERVIEW. |
| EVAL-01 | Interview is COMPLETED | Recruiter submits five integer scores 1–5 | Mean derived; immutable after submission; Candidate read denied. |
| CHAT-01 | Candidate starts Chat before Apply | Application is later created | Existing Conversation links to that Application; no duplicate pair. |
| CHAT-02 | Application is terminal or Job PAUSED/CLOSED/EXPIRED/HIDDEN | Participant sends message | Existing history readable as allowed; send is denied. |
| CHAT-03 | Admin lacks case/capability/reason | Admin requests a conversation | Denied; authorized case read is read-only and audit logged. |
| REPORT-01 | Candidate submits report | Admin has not decided | Job stays visible; report description required; one open report limit enforced. |
| REPORT-02 | Admin resolves a report | No moderation action provided | Resolution rejected. |
| TRANS-01 | Company transfer commits | Former Recruiter uses old membership/socket | Access revoked immediately; new manager receives current authorized access. |
| ADM-01 | Admin without CAN_CREATE_ADMIN changes permission or creates Admin | Request reaches API | Denied and no mutation occurs. |
