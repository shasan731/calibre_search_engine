# Calibre Search

A Flutter app for Android, macOS, and Windows that searches Calibre Content Server, Calibre-Web, generic OPDS, and the included custom JSON library from one place. Results arrive progressively, so slow or unavailable home servers never hold up healthy ones.

## Features

- 147 seed libraries loaded on first launch; each can be tested, disabled, removed, or restored in one tap.
- Calibre CS path search, Calibre-Web query search, generic OPDS search-template discovery, and locally filtered JSON catalogs.
- Progressive concurrent search, deduplication, typed source status, retries, and per-source circuit breakers.
- Automatic platform detection when adding a source.
- Book covers, metadata, formats, and external downloads.
- Reader friendly results with best match ranking, title/author/date sorting, library and format filters, grouped copies with every download option preserved, and OPDS load more.
- Per-source cleartext/self-signed TLS support.

Only search libraries you are authorized to access. Library operators control their content and availability.

## Run locally

Install Flutter 3.50.1, then:

```sh
flutter pub get
flutter run
```

The CI workflow generates platform runner files, analyzes and tests the project, and smoke-builds Android. On `main`, it also builds macOS and Windows.

## Tests

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

Tests use synthetic OPDS fixtures and do not contact public libraries.

## Releases and installation

Push a tag such as `v1.0.1` to build Android APK/AAB, an installable drag-to-Applications macOS DMG, and the Windows portable executable. GitHub Actions publishes the Release with SHA-256 checksums after validating every package.

- Android: enable installation from the browser/file manager, then open the APK. The AAB is intended for store distribution.
- macOS: unsigned/ad-hoc output may require Control-click → Open. Production distribution should add Apple signing/notarization to the workflow.
- Windows: unpack the portable artifact and run `calibre_search_engine.exe`. SmartScreen may require “More info” → “Run anyway.”

CI output is unsigned by default. Never put passwords in `seed_sources.yaml`; credentials belong in platform secure storage. Digest and form-login sources return an explicit authentication status until credentials are supplied.

## Architecture

`lib/adapters` contains pluggable source adapters and fingerprinting. `lib/core` owns HTTP, resilience, models, and fan-out. `lib/sources` persists the editable source list. `lib/ui` contains responsive Material screens. See [DECISIONS.md](DECISIONS.md) for tradeoffs and current limitations.
