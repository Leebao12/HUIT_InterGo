# ADR-013: Application snapshot PDF generation

- Status: Accepted technical default
- Date: 2026-10-07
- Context: Applying with the electronic profile requires a PDF. The PDF must reflect the backend-captured profile and render Vietnamese text consistently in a deployment container.
- Decision: Generate the PDF on the backend with PDFKit and an embedded Be Vietnam Pro font asset from an OFL-licensed font package. When the Candidate selects an uploaded CV, copy the validated PDF bytes to a distinct immutable `APPLICATION_SNAPSHOT` object. In both paths, store the server-captured profile JSON and PDF reference in the immutable Application snapshot.
- Consequences: Rendering is deterministic and does not rely on system fonts or trust a client-authored PDF. The package/font license must be retained in source notices. File upload/DB rollback cleanup remains retryable.
- Reversal: Replace the PDF generator while preserving Vietnamese rendering, exact profile snapshot content, PDF validity and immutable object semantics.
