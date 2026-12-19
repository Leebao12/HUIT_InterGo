# ADR-017: Configure recommendation location matching while BIZ-09 is open

- Status: Accepted technical default; business matching policy remains OPEN.
- Context: The baseline requires every supplied location preference to match in recommendations but does not define normalization or whether matching means exact or regional/substring matching.
- Decision: Use `RECOMMENDATION_LOCATION_MATCH_MODE` as a deployment setting. Development defaults to case-insensitive substring matching to support local discovery. Production has no implicit default; when a Candidate supplies a location preference, the recommendation endpoint returns `SERVICE_NOT_CONFIGURED` until a mode is explicitly selected. Supported technical modes are exact case-insensitive comparison and case-insensitive substring comparison.
- Consequences: This isolates matching behavior from persistence and public catalog values. The development mode is not approved business policy; `docs/open-items.md` remains authoritative until BIZ-09 closes.
