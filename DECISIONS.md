# Engineering decisions

## Foundation

- Flutter is retained as required: one native HTTP-capable codebase covers Android 8+, macOS 12+, and Windows 10+.
- Flutter 3.50.1 is pinned in CI. Platform runners are committed so networking policy and minimum operating-system settings are reproducible.
- The provided 147-source YAML is bundled unchanged and copied into editable local preferences on first launch.
- Seed parsing is release-tested for exactly 147 unique, enabled, structurally valid URLs. A versioned migration and visible restore action recover missing or corrupt local source state.

## Networking and adapters

- A single `HttpService` boundary owns timeouts, redirects, TLS policy, retry/backoff, and error normalization. `PackageHttpService` makes adapters deterministic in tests.
- OPDS parsing is shared while URL construction remains adapter-specific: Calibre CS uses a path segment; Calibre-Web uses `query`; generic OPDS uses the advertised template. Pagination always consumes the feed's `next` URL.
- The custom JSON adapter fetches once per app session and filters title, author, series, and tags locally.
- Search uses a bounded worker queue and emits one `SourceBatch` as each source completes. Five failures open that source's circuit for five minutes.
- Seed `platform_hint` avoids 147 extra fingerprint probes on every search. Newly added sources run ordered live detection.

## Product and storage

- Source configuration is stored with shared preferences. Password material is intentionally excluded from serialized configuration; the secure-storage dependency is reserved for the credential editor.
- Result grouping uses normalized title plus first author but keeps every copy and format available in the detail screen. The best metadata copy is the primary card. Switching grouping off exposes each library copy separately.
- Search keeps OPDS pagination links by source, offers explicit load more, and ignores results from an older query when a new search begins.
- Downloads open with the operating system rather than being stored in-app, keeping ebook reading and file management outside v1.

## CI and distribution

- Pull requests run formatting, analysis, unit/widget tests, and an Android debug build. Main additionally smoke-builds both desktop targets.
- `v*` tags build release outputs on all three operating systems, calculate checksums, and create a draft GitHub Release.
- Builds are unsigned by default. The README documents Android sideloading, Gatekeeper, and SmartScreen behavior.
- macOS release builds receive an ad-hoc signature, outbound-network sandbox entitlement, DMG verification, and a standard Applications shortcut. Production Developer ID notarization still requires Apple credentials.

## Known limitations for the first delivery

- HTTP Basic and MD5/qop=auth Digest credentials are stored in platform secure storage and connected to the source editor. Calibre-Web form-CSRF session login is represented in configuration but still requires its session exchange; all current Calibre-Web seeds permit anonymous reads.
- Export/import, settings for global concurrency/timeouts/theme, lazy metadata enrichment, MSI packaging, and explicit health-check-all controls remain follow-up work. Releases include a DMG and a Windows portable ZIP/EXE.
- Local Flutter was unavailable in the authoring environment. CI is the reproducible, pinned verification environment.
