# UI Design System

## Source and confidence

The visual handoff is `docs/reference/InternGo.pdf`. It is authoritative for visual direction and supplied screen examples. Some decisions in that handoff (including sample filter/catalog values) are not business rules; see `docs/business/enums.md` and `docs/decisions/conflicts.md`. The linked Figma reference could not be accessed during Phase 0; the PDF is sufficient to proceed.

## Visual foundations

- Brand direction: “Đúng việc. Đúng người.” Trustworthy, clear, and moving forward. Be Vietnam Pro is the handoff typeface.
- Base frame: 390 × 844 logical px; responsive QA frame: 360 × 800. Minimum touch target: 48 × 48 dp. Support system text scaling to 200%.
- Color tokens from the handoff: `primary/600 #155EEF`, `primary/50 #EFF4FF`, `navy/900 #0B1F3A`, `gray/900 #101828`, `gray/600 #475467`, `background #F7F9FC`, `success/700 #027A48`, `danger/700 #B42318`, `teal/600 #0E9384`, `amber/500 #F79009`.
- Type scale (size/line-height/weight): H1 32/40/700; H2 24/32/700; Title 20/28/700; Body 16/24/600; Body Small 15/22/400; Label 14/20/400; Small label 13/18/600; Caption 12/16/400.
- Spacing tokens: 4, 8, 12, 16, 20, 24, 32, 40 dp. Radius tokens: control 14, card 20, sheet 28, full pill 42. Card shadow: 0 4 16 at 6% opacity.
- Define color, type, spacing, radius, elevation and motion as centralized Flutter theme tokens. Do not hard-code repeated values in feature screens.
- Maintain readable contrast, minimum touch targets, scalable text and semantic labels.

## Shared components

Primary/secondary/destructive buttons; text fields; search and filter controls; chips; job/company cards; status badges; avatar/logo; upload row; date/time picker; empty/loading/error states; confirmation dialog; bottom navigation; notification row; chat bubble; reason/detail form; accessible snackbars.

## Interaction rules

- Vietnamese copy is primary. Status colors are consistent across list, detail, history and notifications; status meaning is also expressed in text/icon, never color alone.
- Distinguish form validation from server-side permission/state errors.
- Destructive/terminal actions require explicit confirmation and show the business consequence.
- Loading, no-results, offline, permission-denied and retryable provider failures have designed states.
- Avoid presenting an unapproved profile-completeness percentage, unsupported JobType/WorkMode catalog or unapproved report upload cap as settled policy.

## Responsive and accessibility baseline

Android phone-first, with scroll-safe layouts on small screens and adaptive width on larger screens. Support system text scaling, keyboard traversal, screen-reader names, adequate contrast, touch targets, focus indication and reduced motion where applicable.
