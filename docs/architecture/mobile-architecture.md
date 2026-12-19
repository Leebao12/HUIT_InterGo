# Mobile Architecture

## Platform and navigation

Flutter targets Android first. Candidate, Recruiter and Admin use the same app with role-aware navigation. Role checks in Flutter improve usability only; every protected operation is checked by the API.

## Client layers

| Layer | Contents |
| --- | --- |
| Presentation | Screens, responsive layouts, reusable components, localization and accessibility semantics. |
| State | Feature-scoped state/controllers; explicit loading, empty, data and error states. |
| Domain | Typed models, use-case orchestration and client-side form validation mirroring (not replacing) server validation. |
| Data | REST repository, Socket.IO client, Firebase Auth/FCM adapters, secure token handling and DTO mapping. |

Feature areas follow `docs/ui/screen-map.md`: auth, candidate profile, discovery, company/job management, applications, interviews, chat, notifications, reports and admin.

## Session and routing

- Firebase Auth owns sign-in and local credential lifecycle. App API calls use a current Firebase ID token; token refresh is delegated to the SDK.
- Backend `401` triggers a fresh-token attempt once, then sign-in routing. `403` does not silently change roles or account state.
- On locked/disabled responses, clear local session and realtime connection. Unlock requires a new login.
- Deep links carry opaque resource identifiers only; destination screens fetch current authorized data from the backend.
- FCM and Socket.IO payloads are hints; they do not carry CVs, report evidence, evaluation data or authorization decisions.

## Offline and cache behavior

No offline mutation queue is part of v1. Read caches may be used for non-sensitive public Job previews and are invalidated/refetched on screen entry. Private Application, CV, Interview, Report and Chat data is fetched under current authorization. Chat messages are sent only while online; failed sends show retry state and use client-generated idempotency keys.

## UI consistency

Use design tokens and screen references in `docs/ui/design-system.md` and `docs/ui/screen-map.md`. All forms surface field errors, preserve safe draft input after recoverable failures, and use stable API error codes for branching. Vietnamese is the initial UI language. Date-time input is localized; wire values are ISO 8601 UTC.
