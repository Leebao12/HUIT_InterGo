# Screen Map

All protected screens fetch current server data and enforce the authorization matrix in `docs/business/authorization-matrix.md`. Screen presence never implies permission.

JobType/WorkMode/industry/education/Interview-mode options come from the configured catalog endpoint. The salary-range filter shown in the PDF is deferred until BIZ-07 defines its semantics; this does not block Job browsing or publish with configured catalog keys. Mode-specific Interview location/link requirements remain open under BIZ-13. The Apply note and Terms/Privacy acceptance shown only in UI handoff are deferred under BIZ-14 and BIZ-15.

| Area | Screens | Main actions / guards |
| --- | --- | --- |
| Shared auth | Splash/onboarding (SH-01–03), role selection (AU-01), sign-in (AU-02), sign-up (AU-03), reset/OTP (AU-04), notification inbox/settings (SH-04–05) | Firebase identity; password reset OTP constraints; no account-enumeration hints. |
| Candidate home/discovery | Setup (C-01), home (C-02), search (C-03), results (C-04), filters (C-04A), Job detail (C-05), Company detail (C-06), recommendations, saved Jobs (C-10) | Public eligibility filters; Job details refreshed before Apply/Save/Report. |
| Candidate profile | Profile overview (C-17)/edit (C-18), Education, Experience, Skills, links, avatar, primary CV (C-19) | Required completeness predicate is contact + ≥1 Education + ≥1 Skill; CV private PDF ≤5 MB. No invented completion percentage. |
| Candidate Applications | Select CV (C-07), consent/submit (C-08), success (C-09), list (C-11), detail (C-12), immutable submitted snapshot and PDF viewer, withdraw confirmation/reason | Candidate sees own record/snapshot; withdraw only SUBMITTED/REVIEWING with reason. PDF bytes use the authorized private-file route. |
| Candidate Interviews | Interview detail/schedule (C-13), reschedule request (C-14), confirm, cancel, history | Show timezone; enforce quotas and overlap; no unapproved decline affordance. |
| Candidate chat | Conversation list (C-15)/thread (C-16) | One Candidate+Job conversation; terminal/paused/closed/expired/hidden states are read-only as applicable. |
| Candidate notifications | Inbox, notification preferences, device registration state | Own notifications; category preferences affect push only. |
| Candidate report | Report form, report status/result | Description required; optional evidence; upload constraints are configurable/dev-only pending policy. |
| Recruiter | Company setup (R-01), home/dashboard (R-02), Job list (R-03), create Job steps (R-04–07), manage Job (R-08), Company profile/view/edit/logo/cover (R-16–17) | Manage Companies currently owned; publish guards; lifecycle separate from moderation. |
| Recruiter Applications | Applicant inbox (R-09), detail (R-10), immutable snapshot and PDF viewer, status processing/reject reason (R-11/R-13) | First explicit detail open moves SUBMITTED→REVIEWING; evaluation guard before final outcome after completed Interview. PDF bytes use the authorized private-file route. |
| Recruiter Interviews | Schedule/edit (R-12), candidate reschedule review, attendance, evaluation form/history, versioned internal notes | Notes are visible only to the current Company owner; no Candidate access. No reschedule decline action until BIZ-04 closes; evaluation exactly five named scores 1–5 and immutable. |
| Recruiter chat | Conversation list (R-14)/thread (R-15) | Only relevant current-Company conversations; enforce lock and Job/Application read-only conditions. |
| Recruiter reports | Published moderation notice/reason | Never expose raw report, reporter identity or evidence without explicit authorization. |
| Admin | Admin home, report queue/detail, evidence viewer, moderation action, Job hide/restore, Recruiter lock/unlock, searchable Company transfer, Admin directory/status/capability, audit history | Every sensitive mutation requires appropriate capability/reason and audit; case Chat is read-only and audited. Company transfer selects a Company with current owner and Job count, then an eligible Recruiter with ID, email and account status; confirmation is required. Admin directory/status/capability and grant/revoke are visible only to an Admin with `CAN_CREATE_ADMIN`; v1 exposes no capability beyond `CAN_CREATE_ADMIN`. |
| System states | Loading, empty, offline, access revoked, account locked, maintenance, generic error | Stable error-code mapping; deep links refetch and reauthorize. |

## Navigation outline

- Candidate primary navigation: Home/Discover, Saved, Applications, Chat, Profile; notifications are reachable from the header.
- Recruiter primary navigation: Dashboard, Jobs, Applications, Chat, Company/Profile; notifications are reachable from the header.
- Admin navigation exposes only granted capabilities within the same application.

## Handoff gaps

The PDF is a visual handoff rather than a complete Admin or state-coverage design. Admin report moderation, evidence viewing, audit history, read-only case Chat, Interview `NOT_HELD`, `COMPLETED`, Evaluation and history, Company transfer, and the minimal `CAN_CREATE_ADMIN` screen are implemented. Admin directory endpoints support Company and Recruiter selection and expose Admin status/current `CAN_CREATE_ADMIN` to authorized operators. The directory does not add or imply any new business capability; future capability delegation remains open under BIZ-08. Use the established tokens and do not add business transitions beyond the state machine.

The Apply consent checkbox is a temporary development copy labeled as unapproved. Replace it only after BIZ-12 supplies approved policy text, versioning, and legal basis.

Bottom-navigation labels may be tuned to the visual handoff, while route access remains server-controlled.
