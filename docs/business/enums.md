# InternGo Enums and Stable Values

Canonical API/database values are uppercase snake case. Display labels are Vietnamese and are mapped in Flutter; clients must not send localized labels as identifiers.

## Closed baseline values

| Name | Values | Notes |
| --- | --- | --- |
| UserRole | CANDIDATE, RECRUITER, ADMIN | Exactly one per account. |
| AccountStatus | ACTIVE, LOCKED, DISABLED | Identifiers normalize baseline terms; transition policy for DISABLED remains limited by docs/open-items.md. |
| JobStatus | DRAFT, ACTIVE, PAUSED, CLOSED, EXPIRED | Lifecycle. |
| JobModerationStatus | NORMAL, HIDDEN | Independent of lifecycle. |
| ApplicationStatus | SUBMITTED, REVIEWING, INTERVIEW, HIRED, REJECTED, WITHDRAWN | Terminal: HIRED, REJECTED, WITHDRAWN. |
| InterviewStatus | PENDING_CONFIRMATION, CONFIRMED, RESCHEDULE_REQUESTED, COMPLETED, NOT_HELD, CANCELLED | See state machines. |
| ReportStatus | SUBMITTED, REVIEWING, RESOLVED, DISMISSED | RESOLVED/DISMISSED terminal. |
| WithdrawReason | OTHER_OFFER, CHANGE_OF_PLAN, PERSONAL_REASON, OTHER | OTHER requires detail. |
| RejectReason | REQUIREMENTS_MISMATCH, POSITION_FILLED, OTHER | OTHER requires detail. |
| InterviewCancelRescheduleReason | SCHEDULE_CONFLICT, PERSONAL_REASON, TECHNICAL_ISSUE, OTHER | Used where the baseline requests cancellation/reschedule reason; OTHER requires detail. |
| InterviewNotHeldReason | CANDIDATE_UNAVAILABLE, RECRUITER_UNAVAILABLE, OTHER | OTHER requires detail. |
| JobReportReason | FAKE_JOB, MISLEADING_INFO, INAPPROPRIATE_CONTENT, OTHER | Description always required. |
| ModerationReason | MISLEADING, FRAUD, POLICY_VIOLATION, OTHER | OTHER detail is retained. |
| ModerationAction | WARNING, HIDE_JOB, LOCK_RECRUITER | RESOLVED requires at least one action. |
| ApplicationDocumentSource | PRIMARY_CV, ELECTRONIC_PROFILE | Candidate selects one source when applying; electronic profile source produces a PDF snapshot. |
| EvaluationCriterion | PROFESSIONAL_KNOWLEDGE_SKILLS, COMMUNICATION_SKILLS, PROBLEM_SOLVING, ATTITUDE_PROFESSIONALISM, POSITION_FIT | Exactly these five dimensions; each submitted score is an integer 1–5 and the mean is arithmetic. |

## Derived technical categories

| Name | Values | Classification |
| --- | --- | --- |
| NotificationCategory | APPLICATION, CHAT, INTERVIEW, REPORT, JOB_ALERT | Technical grouping of the baseline's push events and job alerts; does not change which In-App events are stored. Version the mapping if it changes. |
| AdminPermissionCode | CAN_CREATE_ADMIN, CAN_READ_CASE_CHAT | CAN_CREATE_ADMIN is explicit. CAN_READ_CASE_CHAT names the baseline's required permission gate for case-based Admin Chat; it grants no unrestricted Chat browsing. |
| FilePurpose | CANDIDATE_CV, APPLICATION_SNAPSHOT, REPORT_EVIDENCE, AVATAR, COMPANY_LOGO, COMPANY_COVER | Storage metadata categories only. |
| FileAccessMode | STREAMED | Backend proxy implementation; no public URL is exposed. |
| RecordActorType | USER, SYSTEM | Audit/history attribution only. |

## Values intentionally not frozen

- JobType and WorkMode values are OPEN. The UI handoff examples are design choices, not authoritative enum sets. Persist configured string identifiers until the team approves a catalog.
- Interview delivery-mode values and mode-specific location/link requirements are OPEN under BIZ-13; use nullable configured keys and do not freeze an enum set.
- Salary period/range semantics are OPEN; do not assume a required salary or create a salary filter contract until resolved.
- Recruiter proactive Interview-change reason requirement, values, and detail rules are OPEN under BIZ-03. Keep reason fields optional unless policy approves a requirement; do not add an enum value.
- Apply note and Terms/Privacy acceptance policies are OPEN under BIZ-14/BIZ-15; they do not add Enum values.
- Profile-completeness percentage weights are OPEN; the closed rule is only the required-field completeness condition.
- Notification sub-event names may expand while retaining the four technical push categories above.
