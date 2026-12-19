# ADR-023: Native file selection in Flutter

- Status: Accepted technical default
- Date: 2026-10-07
- Context: Candidate CV, profile image, Company image, and optional Report evidence uploads use backend multipart endpoints. Flutter needs to read a selected file's bytes and preserve its name/MIME type without inventing a storage path or bypassing server validation.
- Decision: Use `file_picker` behind feature repositories for Android-first native selection. Send selected bytes through Dio multipart requests; the backend remains authoritative for content signature, ownership, MIME type, and configurable evidence/company-image limits. Enforce only the baseline's fixed 5 MiB limit in the Candidate CV and Avatar forms.
- Consequences: Uploads use the existing private-file API and do not expose bucket URLs. Replacing the picker later does not change upload contracts or business rules.
- Reversal: Replace the platform picker after demonstrating equivalent file access and Android behavior.
