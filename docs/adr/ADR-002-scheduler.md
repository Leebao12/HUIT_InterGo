# ADR-002: Scheduler execution

## Amendment 2026-10-15 — free shared server

Theo yêu cầu triển khai miễn phí có thể ngủ, API được phép chạy cùng background runner khi `RUN_SCHEDULER=true`. Giữ worker entrypoint độc lập, transaction/advisory lock/batch/retry và lịch sử nghiệp vụ. Server ngủ thì tác vụ nền trễ; khi thức xử lý bù. Không bật worker riêng trả phí hoặc seed trong startup. Readiness kiểm tra lần chạy thành công của runner; shutdown dừng vòng lặp trước khi đóng DB.

- Status: Accepted technical default
- Date: 2026-10-07
- Context: Job and Interview deadlines require durable time-based transitions; hosted scheduler provider was unspecified.
- Decision: Provide a separate worker process in the backend package. It polls every 10 seconds by default, processes up to 100 due Jobs and 100 due Interviews per pass, uses guarded conditional updates, and appends state history in the same transaction. A transaction-scoped PostgreSQL advisory lock allows one scheduler pass at a time. The batch size and interval are environment-configurable. Outbox delivery can be added to this worker with independent retry handling when event consumers are implemented.
- Consequences: Works on a single backend host without a new vendor. Operational monitoring must detect a stopped worker. A managed scheduler/queue can later trigger the same handlers.
- Reversal: Replace the trigger mechanism without changing transition use cases or persisted state.
