# InternGo Business Rules

Status labels:
- CLOSED: directly stated by the authoritative implementation baseline.
- BASELINE-DERIVED: the smallest transition needed to realize an explicit baseline rule; it adds no user-visible state.
- OPEN: listed in docs/open-items.md; do not treat a technical placeholder as approved policy.

## Product and roles

- InternGo is an Android-first recruitment MVP with Candidate, Recruiter, and Admin roles.
- Each account has exactly one role. Candidate and Recruiter choose at registration; Admin creation is restricted to the secure bootstrap/admin-permission flow.
- Admin operates in the same Flutter application; there is no web Admin MVP.
- Firebase Authentication proves identity. Backend and PostgreSQL determine role, account status, ownership, and permissions.

## Authentication and account access

- Password minimum is 8 characters. No uppercase, digit, or symbol requirement is imposed by the baseline.
- Password reset uses a six-digit backend-managed email OTP valid for five minutes, with at most five wrong attempts, at least 60 seconds between resends, and at most three requests/hour/email. A new OTP invalidates the previous one. IP throttling is configurable.
- Successful reset changes the Firebase password, revokes existing refresh sessions, and requires login again.
- Locking a user revokes sessions, disconnects Socket.IO, denies protected API access, and prevents push delivery. Unlocking requires a new login.
- The first Admin is created by a secure script. Only an Admin granted can_create_admin may create Admins or grant/revoke that permission; each change is audited.
- Do not expose password, OTP, Firebase token, private CV content, or credentials in logs or production responses.

## Candidate profile and CV

- Profile completeness requires contact information, at least one Education, and at least one Skill.
- Experience, introduction, desired location, desired job type, avatar, and personal links are optional.
- A Candidate has at most one primary CV PDF at a time. It must be a PDF no larger than 5 MB and is private.
- On Apply, the Candidate chooses the primary PDF or the electronic profile. If the profile is chosen, the system generates a PDF; if the primary CV is chosen, the system copies its bytes to a distinct immutable snapshot object.
- Application stores an immutable snapshot of the profile and selected/generated PDF at submission time. Later profile or CV changes/deletion do not mutate that snapshot.
- Snapshot excludes authentication tokens, passwords, Firebase credentials, and unrelated account/security settings.
- The UI handoff shows a share-consent checkbox on Apply. The baseline does not define the legal requirement or approved copy; until BIZ-12 closes, only the clearly labelled `DEVELOPMENT_UNAPPROVED` configurable development default may enforce it. Production must explicitly configure consent mode and, when required, a text-version identifier; this does not itself approve consent copy or legal basis.
- Apply note/cover-message persistence and Terms/Privacy acceptance are not specified by the baseline; defer them under BIZ-14/BIZ-15.
- Every file read is authorized by the Backend against current PostgreSQL permissions.

## Company and Job

- A Recruiter may manage multiple Companies; each Company has one current managing Recruiter.
- Publish-ready Company fields: name, industry, description, address, contact email, and phone. Logo, website, and tax code are optional.
- Admin Company transfer requires a reason, database transaction, and audit. Transfer includes Jobs, Applications, Chat, and business history. The former Recruiter loses access immediately; realtime room access and event delivery update immediately.
- Job lifecycle is independent of moderation. Job lifecycle values are DRAFT, ACTIVE, PAUSED, CLOSED, EXPIRED; moderation is NORMAL or HIDDEN.
- New Jobs start DRAFT. Publishing requires valid Company, title, description, requirements, job type, workplace/location mode, future deadline, and at least one Skill. Salary is optional.
- ACTIVE Jobs receive new Applications only while not past deadline, moderation is NORMAL, and publish conditions remain valid.
- PAUSED Jobs do not accept new Applications; permitted work on prior Applications may continue. Resume is allowed only while the Job remains valid and before deadline.
- CLOSED is terminal and accepts no new Applications; prior Application processing may continue.
- ACTIVE/PAUSED Jobs become EXPIRED after deadline. EXPIRED cannot be extended or resumed; a new Job is required.
- HIDDEN blocks public visibility and new Job-related actions under the visibility/access matrix. Restore does not override lifecycle or deadline.
- Candidate Job visibility combines lifecycle, deadline, moderation, Recruiter status, and Company validity where applicable.
- Saved Job is independent from Apply; uniqueness is Candidate + Job.

## Application

- A Candidate has at most one Application for a Job while the Candidate identity relationship remains valid. Withdraw does not enable re-application.
- Status values: SUBMITTED, REVIEWING, INTERVIEW, HIRED, REJECTED, WITHDRAWN.
- SUBMITTED becomes REVIEWING only on the Recruiter's first explicit Application-detail open. Listing, notification, prefetch, and background fetch do not trigger it.
- Recruiter may move REVIEWING directly to HIRED or REJECTED without an Interview.
- If any Interview is COMPLETED, a submitted Evaluation is required before final HIRED/REJECTED processing.
- Candidate may withdraw only from SUBMITTED or REVIEWING; a reason code is required and OTHER requires explanation.
- HIRED, REJECTED, and WITHDRAWN are terminal.
- Status transitions, history, and related notifications are committed transactionally.
- If a Job is HIDDEN, Candidate retains access to their own existing Application and snapshot and may withdraw if the Application state permits; other new Job actions are blocked.

## Interview and Evaluation

- Interview statuses: PENDING_CONFIRMATION, CONFIRMED, RESCHEDULE_REQUESTED, COMPLETED, NOT_HELD, CANCELLED.
- An Application has no more than one active Interview at once. Candidate and Recruiter active schedules cannot overlap; intervals are half-open [start,end).
- A newly scheduled or proposed Interview start must be strictly in the future. This is derived from the closed requirement that the Candidate confirms before `scheduled_start`; a stale reschedule proposal cannot be accepted.
- Candidate may submit at most two reschedule requests per Application + round. The original time remains reserved while a request is unresolved.
- If the Job is HIDDEN, Candidate and Recruiter cannot take new Interview actions; scheduled system expiry/cancellation continues. Authorized history remains readable.
- A PENDING_CONFIRMATION Interview reaching scheduled_start without confirmation is SYSTEM CANCELLED. An unresolved RESCHEDULE_REQUESTED Interview reaching scheduled_start is SYSTEM CANCELLED.
- CONFIRMED remains CONFIRMED after scheduled_end and is shown overdue. It never auto-completes.
- Recruiter may mark COMPLETED from scheduled_start onward. Completing an Interview returns the Application to REVIEWING as stated by the baseline.
- NOT_HELD is allowed only from CONFIRMED at/after scheduled_start, requires reason, creates no Evaluation, and leaves Application INTERVIEW. A replacement may use the same round.
- Recruiter may proactively change an Interview before scheduled_start; the Candidate must confirm the resulting schedule again. The exact optional reason taxonomy is OPEN.
- Interview mode catalog and per-mode location/meeting-link requirements are OPEN; the API accepts a nullable configured mode identifier and optional descriptive location/link while BIZ-13 is unresolved.
- If Candidate account becomes disabled during an active Interview, the system cancels that Interview and moves the Application to REVIEWING under the explicit baseline exception.
- Evaluation is allowed only after COMPLETED; contains exactly five integer scores 1–5 for professional knowledge/skills, communication skills, problem solving, attitude/professionalism, and position fit; no N/A; arithmetic mean. Submitted Evaluation is immutable. Candidate cannot read it; authorized Recruiter may read/write it; Admin is read-only only when authorized.
- Recruiter internal Interview notes are versioned/audited and visible only to the current managing Recruiter; Candidates never read them. Company transfer moves the associated business history to the new Recruiter.
- Every required reason uses a reason code. OTHER requires explanatory text. The Recruiter proactive-change reason-code set remains OPEN.

## Chat and notifications

- Chat is text-only, persistent, and realtime through Socket.IO.
- At most one Conversation exists per Candidate + Job. It is created on the first message, may start before Apply, and is linked to the Application when one is created; merely opening a thread does not create an empty Conversation.
- Chat is read-only for terminal Applications and for Jobs in PAUSED, CLOSED, or EXPIRED. HIDDEN preserves authorized history but blocks new messages. A locked Recruiter loses Chat access; Candidate may retain history as allowed by the matrix.
- Admin may read Chat only for a supplied case, reason, and granted permission; every read is audited. Admin Chat is read-only.
- In-App notifications are retained according to applicable data purpose. Push is category-controlled and sent only to valid, non-revoked device sessions with permission enabled.
- When a Recruiter is LOCKED, In-App events continue to be recorded but the locked Recruiter cannot read them; after unlock and a fresh login, prior events can be read. A DISABLED account cannot read In-App events and receives no Push.
- Events include Application, Chat, Interview, Report resolution, and Withdraw updates. Deep links route only; destination data is fetched again from the Backend.

## Recommendation

- Recommendation is rule-based only: no AI/ML, no match score, no match percentage.
- At least one Skill must match. Every supplied supported preference (industry/education, location, and Job type) must match using AND semantics.
- Exclude Jobs already applied to; sort eligible Jobs newest first; do not rank by number of matched criteria.
- Show readable reasons for matches. If optional profile data is incomplete, the system may show generally eligible recent Jobs and prompt profile completion.

## Reports, moderation, and Admin

- At most one open report per Candidate + Job. Another may be created after the prior report is RESOLVED or DISMISSED.
- Report statuses: SUBMITTED → REVIEWING → RESOLVED or DISMISSED.
- Report reason is FAKE_JOB, MISLEADING_INFO, INAPPROPRIATE_CONTENT, or OTHER. Description is required; evidence images are optional.
- Creating a Report does not hide a Job.
- RESOLVED confirms a violation and requires at least one action. DISMISSED records insufficient evidence/no confirmed violation.
- Actions: WARNING, HIDE_JOB, LOCK_RECRUITER. Moderation reasons: MISLEADING, FRAUD, POLICY_VIOLATION, OTHER.
- Recruiter sees only the published moderation decision and reason, never the raw report, reporter identity, or evidence absent explicit authorization.
- All moderation, lock/unlock, transfer, Admin permission, and case-based access mutations are authorized and audited.

## Data lifecycle boundary

- Retention periods, legal deletion handling, and deletion of retained snapshots/audits/evidence are OPEN.
- Until policy is resolved, do not run automated permanent deletion or claim a retention period. Preserve access-control revocation and support a future configurable retention service.
