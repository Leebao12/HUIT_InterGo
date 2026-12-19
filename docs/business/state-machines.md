# InternGo State Machines

State names use docs/business/enums.md. Guard failures return stable API error codes. All persistent transitions append history and use a transaction.

## Job lifecycle

| From | To | Actor/trigger | Guard |
| --- | --- | --- | --- |
| DRAFT | ACTIVE | Recruiter publish | Company and required Job data valid; deadline in future; at least one Skill. |
| ACTIVE | PAUSED | Owning Recruiter | Job is not terminal; HIDDEN does not bypass authorization. |
| PAUSED | ACTIVE | Owning Recruiter resume | Job remains publish-valid and deadline is future. |
| ACTIVE | CLOSED | Owning Recruiter | Close is terminal. |
| PAUSED | CLOSED | Owning Recruiter | Close is terminal. |
| ACTIVE | EXPIRED | System scheduler | Deadline reached. |
| PAUSED | EXPIRED | System scheduler | Deadline reached. |

CLOSED and EXPIRED have no outgoing lifecycle transitions. Moderation is orthogonal: NORMAL → HIDDEN and HIDDEN → NORMAL are Admin moderation operations. Restore never changes lifecycle or deadline.

## Application

| From | To | Actor/trigger | Guard |
| --- | --- | --- | --- |
| — | SUBMITTED | Candidate Apply | Eligible Job; no prior Candidate-Job Application; snapshot and history committed atomically. |
| SUBMITTED | REVIEWING | Recruiter opens detail | Only first explicit detail open; not list, notification, prefetch, or background fetch. |
| SUBMITTED | WITHDRAWN | Candidate withdraw | Allowed state; reason code required; terminal. |
| REVIEWING | INTERVIEW | Recruiter starts interview process | Application and Job interaction permissions valid. |
| REVIEWING | HIRED | Recruiter hires | Evaluation required if any Interview is COMPLETED; terminal. |
| REVIEWING | REJECTED | Recruiter rejects | Reject reason required; Evaluation required if any Interview is COMPLETED; terminal. |
| REVIEWING | WITHDRAWN | Candidate withdraw | Reason required; terminal. |
| INTERVIEW | REVIEWING | Recruiter completes Interview | Interview COMPLETED; Evaluation may then be entered before final decision. |
| INTERVIEW | REVIEWING | System disables Candidate with active Interview | Explicit baseline exception; related active Interview is SYSTEM CANCELLED. |

INTERVIEW remains INTERVIEW through NOT_HELD and same-round replacement scheduling. HIRED, REJECTED, and WITHDRAWN are terminal. A Job becoming HIDDEN does not erase prior Applications or snapshots.

## Interview

| From | To | Actor/trigger | Guard |
| --- | --- | --- | --- |
| — | PENDING_CONFIRMATION | Recruiter schedules or accepts proposed new slot | `scheduled_start` is in the future; no other active Interview for the Application; no Candidate/Recruiter overlap. |
| PENDING_CONFIRMATION | CONFIRMED | Candidate confirms | Before scheduled_start. |
| PENDING_CONFIRMATION | CANCELLED | System expiry | scheduled_start reached without confirmation. |
| PENDING_CONFIRMATION | CANCELLED | Candidate/Recruiter cancel | Required reason code and authorization. |
| CONFIRMED | RESCHEDULE_REQUESTED | Candidate requests reschedule | Proposed `scheduled_start` is in the future; quota below 2 for Application + round; old slot remains reserved. |
| CONFIRMED | PENDING_CONFIRMATION | Recruiter proactively changes schedule | Before the current scheduled_start; replacement scheduled_start is in the future; Candidate must confirm the new schedule again. BASELINE-DERIVED: reuses the existing confirmation state. |
| CONFIRMED | COMPLETED | Recruiter marks completed | At or after scheduled_start. |
| CONFIRMED | NOT_HELD | Recruiter marks not held | At or after scheduled_start; reason required; no Evaluation. |
| CONFIRMED | CANCELLED | Candidate/Recruiter cancel | Required reason and authorization. |
| RESCHEDULE_REQUESTED | PENDING_CONFIRMATION | Recruiter accepts request | Proposed slot replaces current slot; Candidate must confirm it. |
| RESCHEDULE_REQUESTED | CANCELLED | System expiry | scheduled_start reached while unresolved. |
| RESCHEDULE_REQUESTED | CANCELLED | Candidate/Recruiter cancel | Required reason and authorization. |

Creating the first Interview from a REVIEWING Application also changes the Application to INTERVIEW in the same transaction. A replacement Interview after NOT_HELD remains within the existing INTERVIEW Application state. Candidate reschedule quota is aggregated across every Interview record in the same Application + round, including replacements.

COMPLETED, NOT_HELD, and CANCELLED end that Interview record. A replacement after NOT_HELD uses the same round. The Recruiter decline/reject outcome for a Candidate reschedule request is OPEN; no decline transition is defined until approved. CONFIRMED past scheduled_end stays CONFIRMED and is only displayed as overdue.

## Evaluation

No Evaluation → submitted after Interview is COMPLETED. Exactly five integer scores in [1,5]; mean is derived from the five scores. Submission is immutable. An Evaluation cannot be created for NOT_HELD.

## Job Report

SUBMITTED → REVIEWING → RESOLVED or DISMISSED. RESOLVED requires one or more moderation actions in the same transaction. DISMISSED requires no action. Only one SUBMITTED/REVIEWING Report may exist per Candidate + Job.

## Account access

ACTIVE → LOCKED revokes sessions and Socket.IO access. LOCKED → ACTIVE restores account status but requires a fresh login. DISABLED is recognized by the baseline; creation/deletion/retention transitions are not generalized beyond the explicit active-interview exception until policy is resolved.

## Orthogonal access policies

Chat read-only behavior and Job visibility are policy predicates, not additional business states. They are defined in docs/business/authorization-matrix.md and docs/business/business-rules.md.

A HIDDEN Job blocks new Candidate/Recruiter Interview actions while scheduled system expiry/cancellation still runs. Candidate access to their existing Application/Snapshot and an otherwise-eligible Withdraw are explicit exceptions. Whether Recruiters may continue processing prior Applications for a HIDDEN Job is tracked as BIZ-11; implementation must keep that check behind the centralized visibility policy.
