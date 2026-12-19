# ADR-024: Android PDF rendering for Application snapshots

- Status: Accepted
- Date: 2026-10-07
- Related open item: TECH-24

## Context

Application snapshot documents are private PDFs. The API already authorizes access to the stored file using the signed-in account and current Application relationship. The Android-first Flutter client needs to display those bytes without exposing an object path or introducing a public file URL.

## Decision

Use Android's platform `PdfRenderer` through a Flutter `MethodChannel`. Render one page at a time on a single background executor, cap the rendered bitmap dimensions, and keep the PDF in the app-private cache only while the native renderer needs it. Delete the staged file immediately after opening when supported, and retry deletion when the document closes.

The Flutter repository downloads the PDF through the existing bearer-authenticated `/v1/files/{fileId}` route. Rendering remains a client concern and does not change Application, snapshot, or authorization semantics.

## Consequences

- The in-app PDF viewer is available on Android. Other platforms show a clear unsupported-renderer state until a platform-specific implementation is selected.
- No Flutter PDF package or signed-URL behavior is added to the API.
- The platform-channel renderer can be replaced by a Flutter package behind `SnapshotPdfRenderer` without changing repository or business contracts.
- At the time this ADR was written, Android device verification had not been completed. See the dated implementation status below for the current result.

## Implementation status — 2026-10-08

- A fresh development APK built successfully and launched on the Android 14/API 34 emulator.
- The Candidate opened an Application snapshot through the authenticated API route, and the PDF rendered in the Android viewer.
