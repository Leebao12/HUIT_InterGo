# ADR-015: Android Kotlin compilation cache

- Status: Accepted technical workaround
- Date: 2026-10-07
- Context: Windows Android debug builds failed while the Kotlin Gradle Plugin closed incremental caches for the Firebase Flutter plugins. The failure reproduced after placing the Pub package cache on the project drive and cleaning generated build output.
- Decision: Disable Kotlin incremental compilation with `kotlin.incremental=false` for the Android project. This keeps Kotlin compilation deterministic across local drives and avoids relying on a corrupted plugin cache.
- Consequences: Clean Android builds take longer because Kotlin sources are recompiled. Dart analysis and Flutter unit tests are unaffected.
- Reversal: Re-enable incremental compilation after a clean build on supported Android/Kotlin toolchains no longer reproduces the cache registration failure.
