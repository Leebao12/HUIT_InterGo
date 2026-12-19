---
id: 9lauwa
title: Max 2 Android AVDs (4GB main, 3GB low-end)
layer: project
category: preference
status: proposed
tags: []
createdAt: '2026-11-26T03:03:24.822Z'
updatedAt: '2026-11-26T03:07:29.694Z'
---

Default build/run on main Android AVD Medium_Phone_API_37.0 (4096 MB RAM). Only use secondary AVD InternGo_Test_2 (3072 MB RAM) when explicitly asked to test on 2 devices. Keep at most 2 AVDs total and delete any extra/unused AVDs or temp caches. When the user asks to open the emulator to view the UI ('mở tôi xem'), run lutter emulators --launch Medium_Phone_API_37.0 so the window is visible; for normal builds/tests, run headless/background.

**Why:** Stated by user BaoAnh109 on 2026-11-26.
