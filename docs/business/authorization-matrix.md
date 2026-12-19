# InternGo Authorization Matrix

Every request authenticates the Firebase ID token, resolves the PostgreSQL User, then checks role, account status, ownership, resource state, and any required capability. Flutter route hiding is not authorization.

Legend: Own = Candidate's own resource; Company = a Company currently managed by the Recruiter; Case = case/reason/permission-gated and audited; — = denied.

| Resource / action | Candidate | Recruiter | Admin |
| --- | --- | --- | --- |
| Current Candidate profile | Own read/write | — | Only when an authorized support purpose exists |
| Education/Experience/Skills/Links | Own read/write | — | Only when authorized |
| Primary CV | Own upload/read/replace/delete under file rules | Read only through an authorized Application snapshot | Authorized support only |
| Public eligible Job | Read | Company read/write | Read/moderate by permission |
| Job publish/pause/resume/close | — | Current Company owner; lifecycle guards apply | No lifecycle edit unless a defined Admin rule exists |
| Saved Job | Own read/write | — | — |
| Application | Own read; withdraw only when allowed | Company-owned read/process; first detail open performs REVIEWING transition | Read-only with a supplied support purpose and audit; no status edit |
| Application snapshot | Own read | Read only for a Company-owned Application | Read-only with a supplied support purpose and audit |
| Interview | Own relevant confirm/reschedule/cancel actions | Company-owned schedule/process/evaluation actions | Read-only with a supplied support purpose and audit |
| Evaluation | — | Create/read for Company-owned completed Interview | Read-only with a supplied support purpose and audit |
| Internal Interview notes | — | Read/write for currently managed Company | Denied unless an explicitly authorized case purpose is established; no generic access |
| Chat | Relevant Candidate-Job read/write under access policy | Relevant current-Company read/write under access policy | Read-only, case + reason + permission + audit |
| Job Report | Reporter may see own status/result; submit under rules | Published decision/reason only; no original report/evidence/reporter identity | Review/process and authorized evidence access |
| Notification/preferences/device token | Own read/update while ACTIVE | Own read/update while ACTIVE; LOCKED cannot read notifications | Own read/update only when account is ACTIVE |
| Company | Read public profile and images for an eligible Company/Job | Current owner read/write | Transfer with reason/transaction/audit; no general support read implied |
| Recruiter account lock/unlock | — | — | Authorized Admin operation; session revocation required |
| Job moderation | — | — | Authorized hide/restore; must not alter lifecycle |
| Admin creation/permission | — | — | can_create_admin is required to create Admins or grant/revoke that capability; every change audited. Other capability grants deny by default until their delegation flow is approved. |
| Audit log | — | — | Authorized Admin read; sensitive changes are immutable evidence |

## Resource guards

- Locked or DISABLED users cannot access protected endpoints; unlock does not restore prior sessions.
- A transfer changes Company ownership transactionally. Former Recruiters immediately lose access to Company resources and Socket.IO rooms; new events go to the new owner.
- HIDDEN Job: Candidate retains own existing Application/snapshot and may withdraw if state permits; new Job actions are blocked. Authorized parties may read retained Chat history, but cannot send messages.
- HIDDEN Job: Candidate and Recruiter cannot schedule, confirm, reschedule, cancel, or record Interview outcome; system expiry/cancellation still runs. Interview history remains readable to authorized parties.
- HIDDEN Job: Recruiter processing of prior Applications is BIZ-11 OPEN; until approved, use the centralized conservative development default recorded there rather than adding a new transition.
- PAUSED/CLOSED/EXPIRED Job: no new Apply; related Chat is read-only. Prior Application processing remains available where the baseline permits.
- Terminal Application (HIRED/REJECTED/WITHDRAWN): Chat is read-only.
- File access uses database authorization at request time and private object paths; guessed IDs or prior URLs do not grant access.
- Candidate access to Company logo/cover is through an eligible public Company/Job profile only; Recruiter contact email, phone and tax code are not included in the Candidate-facing Company view.
- Notification/deep-link payloads never grant access. The destination refetches the resource and re-checks this matrix.
- A Candidate can read retained Chat history when the Job is HIDDEN or the Recruiter is locked if Candidate access remains valid; HIDDEN/locked conditions block sending. A locked Recruiter cannot read Chat or notifications.
- Admin case-based Chat requires a case identifier, reason, and the case-chat capability; audit actor, time, conversation, case, and reason.
- Admin reads of Application history, snapshots, Interviews and Evaluations require a supplied support purpose and create an audit record. This does not grant mutation rights or unrestricted file access.

## Account-state note

The baseline names ACTIVE/LOCKED/DISABLED conditions but does not define a complete legal deletion or retention workflow. Do not infer data erasure or retention from this access matrix; see docs/open-items.md.
