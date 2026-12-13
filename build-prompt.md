# BUILD PROMPT — Unified Calibre Library Search App

You are an expert cross-platform app engineer. Build the complete application described below, end to end: code, tests, CI, and release pipeline. Make reasonable choices where unspecified, record every notable decision in DECISIONS.md, and do not stall — ask only if truly blocked.

## 1. Product

One app that searches a list of self-hosted Calibre libraries (Calibre Content Server, Calibre-Web, generic OPDS) **simultaneously from a single search box**, and lets the user add/remove/toggle library sources at runtime.

- **Platforms:** Android, macOS, Windows — from ONE codebase.
- **Distribution:** users install from GitHub Releases. All builds, tests, and release artifacts are produced by **GitHub Actions** (nothing requires a local build to publish).

## 2. Tech stack (fixed decision)

- **Flutter (stable channel), Dart.** One codebase targets Android + macOS + Windows; native HTTP clients mean the CORS restrictions of these servers are irrelevant; mature tooling; CI-friendly.
- Suggested packages (equivalents allowed): `dio` (HTTP), `xml` (Atom/OPDS parsing), `drift` or `hive` (local cache/config), `flutter_secure_storage` (credentials).
- Minimum OS: Android 8+ (API 26), macOS 12+, Windows 10+.
- If you strongly prefer another stack (e.g. Tauri 2), write the rationale in DECISIONS.md — but default to Flutter.

## 3. The sources — technical contract (verified against 148 live servers, 2026-12-13)

Three interface families were found in the field. Your adapters must implement exactly this contract:

**Family A — Calibre Content Server (native calibre), ~112 of the seed sources:**
- Fingerprint: `Server: calibre X.Y.Z` response header; page title `calibre`; `calibre.appcache` marker; `/mobile` route exists.
- Search: `GET /opds/search/<URL-encoded query>` — the query is a **path segment**, NOT a query param. Response: Atom feed.
- Pagination: 30 entries/page; `offset` query param; feed carries `rel="first"`, `rel="last"`, `rel="next"` links — **follow the feed's links, don't synthesize URLs**.
- Book entry fields: `<title>`, `<author><name>` (first author only), `<id>urn:uuid:...`, `<updated>`, `<published>`, `<dc:date>` (original pub date).
- Download links: `<link rel="http://opds-spec.org/acquisition">` → `/get/<format>/<book_id>/<library_id>` with `length` + `mtime` attrs. Cover: `/get/cover/<id>/<lib>`. Thumbnail: `/get/thumb/<id>/<lib>`.
- Optional auth: two seed sources return `401` + `WWW-Authenticate: Digest realm="calibre", algorithm=MD5` — support HTTP Digest (and Basic) credentials per source.
- `library_id` query param exists (multi-library servers); take the default library_id from the `rel="start"` link of `/opds`.
- The HTML `/` page embeds the whole library (3–4 MB) for client-side search — do NOT use it for search; OPDS only.

**Family B — Calibre-Web / Calibre-Web Automated (CWA), ~28 of the seed sources:**
- Fingerprint: page title contains `Calibre-Web`; `/login` returns 200 with a `csrf_token` form field; OPDS feed branded `github.com/janeczku/calibre-web`; `/opds/osd` OpenSearch descriptor exists.
- Search: `GET /opds/search?query=<term>` — the query IS a **query param** (opposite style of Family A; do not confuse them). Response: Atom feed.
- Catalog: `/opds` (nav), `/opds/books` (alphabetical), `/opds/new`, `/opds/shelfindex`.
- Book entry fields: `<title>`, `<id>urn:uuid:...`, `<author><name>` (first author only), `<updated>`, `<published>`, `<dcterms:language>` (3-letter).
- Cover: `/opds/cover/<book_id>`. Download: `/opds/download/<book_id>/<format>/` (attrs: `length`, `title`=format name, `mtime`, `type`).
- HTML equivalents: `/book/<id>` detail page, `/cover/<id>/0`, `/download/<id>/<format>`. HTML search `/search?query=` 302-redirects to `/search/stored/?query=` — prefer OPDS.
- Auth: `POST /login` with `csrf_token` (scrape from `GET /login`), `username`, `password`, `remember_me` → session cookie. All current seed instances allow anonymous reads, but implement the form-login flow for future restricted instances.

**Family C — custom JSON API (1 seed source: `http://50.70.209.108:5000/`):**
- Fingerprint: `/api/books` returns a JSON array; page served by waitress.
- `GET /api/books` → full library array (813 books) with fields: `authors` (array), `comments` (HTML), `formats`, `has_cover`, `id`, `pubdate`, `series`, `series_index`, `tags`, `title`.
- **No server-side search** — `?search=`/`?q=`/`?title=`/`?query=` all return the full list. Adapter must fetch-all once, cache, and filter locally.
- Cover `/cover/<id>`, download `/download/<id>/<format>`.

**Family D — generic OPDS fallback:** any `/opds` returning Atom that matches neither A nor B → parse the `rel="search"` link template and substitute `{searchTerms}`; follow `rel="next"`. This covers future OPDS-conformant servers (Kavita, Komga, ...) without new code.

**Cross-cutting field facts (handle these):**
- **No source sends CORS headers.** Fine for a native app; keep the HTTP layer behind an interface anyway (a future web build would need a server-side proxy).
- Several `https://` sources use **self-signed certificates** → per-source `verify_tls` flag.
- One source 301-redirects `/opds` → `/opds/` (follow redirects, max 3).
- One source (calibre 6.3.0) returns OPDS `404 Library not found` → mark degraded, try `/mobile` fallback.
- One source returns OPDS `500` → retry once, then report degraded.
- Several hosts are **intermittent** (time out sometimes, succeed other times) → retry + circuit breaker are mandatory.
- OPDS entries expose only the first author and no tags/series for families A/B — this is expected, not a bug. Don't try to scrape the 3–4 MB HTML pages for search.

## 4. Seed sources

`assets/seed_sources.yaml` (provided alongside this prompt — 147 URLs verified working on 2026-12-13, with per-source hints: `platform_hint`, `auth_kind`, `verify_tls`). Load it on first launch as the default source list (user can disable/remove any). Schema per entry:
```yaml
sources:
  - id: string          # stable slug
    url: string
    adapter: auto       # auto | calibre-cs | calibre-web | custom-json | opds-generic | disabled
    platform_hint: string
    auth_kind: none | digest | form-csrf
    username: string | null      # for digest/form-csrf
    password_env: string | null  # secret reference; actual secret in secure storage
    verify_tls: bool
    timeout_ms: int    # default 20000
    enabled: bool
```

## 5. Features (v1 scope)

1. **Unified search:** one query box → parallel fan-out to all enabled sources → merged results with a source badge per result. **Stream results progressively** (render each source's results as they arrive; don't wait for the slowest of 147 sources). Overall query timeout ~30s. "Load more" pagination. Optional dedupe toggle (by title+first-author). Per-source status chips (ok / degraded / down / timeout).
2. **Source manager:** list with health status; **add source by URL with automatic fingerprinting** (show detected platform + capabilities before saving); edit auth (none/digest/form-csrf) and verify_tls; "Test connection" action (fingerprint + 1-item search smoke test); import/export the source list as YAML/JSON; enable/disable per source.
3. **Book detail:** cover (fetched respecting per-source TLS settings), title, authors, source, description; list of available formats; download button opens the format URL via platform mechanism (external browser / share sheet); "Open library page" where a detail URL exists.
4. **Resilience:** per-source timeout (default 20s); 2 retries with exponential backoff; circuit breaker (5 consecutive failures → open 5 min → half-open probe); **partial success is the norm** — one dead source never fails the query; a health/status screen.
5. **Settings:** global timeout, global concurrency cap, theme, clear cache, reset to seed sources.

## 6. Adapter architecture (pluggable, required)

```ts
interface Adapter {
  id: string;                       // calibre-cs | calibre-web | custom-json | opds-generic | unknown
  fingerprint(): Promise<Fingerprint>;      // classify + capability flags
  search(query: string, page: number): Promise<SearchResult>;  // { books, hasNext } or typed error
  getBook(id: string): Promise<Book | null>;                  // enrichment, optional
  downloadUrl(book: Book, format?: string): string | null;
  healthCheck(): Promise<"ok" | "degraded" | "down">;
}
```

**Fingerprinting rules (implement exactly these, in order):**
1. `GET /` → inspect `Server` header, `<title>`, `calibre.appcache` marker.
2. `Server: calibre *` or appcache marker → **calibre-cs**; probe `/opds`: 200+atom ⇒ OPDS adapter; 401 ⇒ digest variant; 404/500 ⇒ degraded (try `/mobile`).
3. Title contains `Calibre-Web` OR `/login` returns 200 with `csrf_token` ⇒ **calibre-web**; probe `/opds` + `/opds/osd`.
4. `/api/books` (or any `/api/*`) returns a JSON array ⇒ **custom-json**; send a test query and compare counts — if unfiltered, use local-filter mode.
5. `/opds` returns Atom but matches neither 2 nor 3 ⇒ **opds-generic** (search-template substitution).
6. Nothing matched ⇒ **unknown**: health-check only, excluded from search, reported as `unsupported` with what was observed (headers/title) logged for the operator.

**Single HttpClientService** wrapping all outbound requests: per-source TLS verification toggle, digest auth, form-login with CSRF scraping, timeouts, redirect following (≤3), per-source concurrency ≤ 2, global token-bucket rate limit (default 5 req/s per source), retries with backoff. All adapter errors are typed (`Timeout`, `AuthRequired`, `Http4xx/5xx`, `ParseError`, `Unsupported`) — never raw exceptions leaking to the UI.

## 7. Unified book model

```jsonc
{
  "source_id": "string", "source_name": "string",
  "platform": "calibre-cs | calibre-web | custom-json | opds-generic | unknown",
  "id": "string",                 // source-scoped (urn:uuid:... or numeric id)
  "title": "string",
  "authors": ["string"],          // first-author-only for OPDS families; full for custom-json
  "series": "string|null", "series_index": "number|null",
  "tags": ["string"], "publisher": "string|null",
  "language": "string|null",     // 3-letter when present
  "published_date": "string|null", "updated_date": "string|null",
  "description": "string|null",  // HTML stripped
  "formats": [ { "format": "epub", "url": "string", "size_bytes": "number|null", "mtime": "string|null" } ],
  "cover_url": "string|null", "thumbnail_url": "string|null",
  "detail_url": "string|null", "download_url": "string|null"  // preferred: epub > pdf > first
}
```

## 8. Platform-specific requirements

- **Android:** `INTERNET` permission; `network_security_config.xml` with `cleartextTrafficPermitted="true"` (most sources are plain `http://` — Android blocks cleartext by default); target latest stable SDK.
- **macOS:** ATS exception in Info.plist (`NSAppTransportSecurity` → `NSAllowsArbitraryLoads`) — needed for http sources and self-signed certs.
- **Windows:** standard configuration.
- **Signing:** CI produces **unsigned/ad-hoc builds by default**; support optional signing via repo secrets (`ANDROID_KEYSTORE_*`, `MACOS_CERT_*`/notarization, `WINDOWS_SIGN_*`) — when secrets are absent, build unsigned and print install instructions (Gatekeeper right-click-open, SmartScreen "Run anyway").

## 9. Testing (required, must run headless in CI)

- Unit tests per adapter using **fixture files**: if the directory `calibre-check/` exists in the workspace, use the recorded real responses there (`cs/opds.xml`, `cs/search1.xml`, `cw/opds_books.xml`, `cw/opds_search.xml`, `cw/osd.xml`, `tmp_api.json`) as golden fixtures; otherwise synthesize fixtures matching the shapes in §3.
- Fingerprinting tests: one per family + the unknown/unsupported fallback + the digest-401 variant + the 301-redirect variant.
- Merge/dedupe/pagination tests; circuit-breaker and timeout tests (use a fake clock and a mock HTTP server).
- Widget test: search screen with a mocked source backend where one source fails → partial results render with correct status chips.
- `flutter analyze` clean; `flutter test` green.

## 10. GitHub Actions (required)

- `.github/workflows/ci.yml` (push + PR): format check, `flutter analyze`, unit/widget tests on `ubuntu-latest`; Android debug build smoke test. (macOS/Windows builds on `main` only, to save minutes.)
- `.github/workflows/release.yml` (on tag `v*`): build **Android release APK (+ AAB)**, **macOS .dmg**, **Windows .exe/.msi**; generate SHA256 checksums; create a **draft GitHub Release** with all artifacts attached; use signing secrets when present, otherwise unsigned.
- Pin the Flutter version (setup-flutter action or FVM) so CI is reproducible.

## 11. Repo layout

```
lib/core/        # http service, config, resilience (retry/circuit breaker), secure storage
lib/adapters/    # one file per adapter + fingerprinter + registry
lib/sources/     # source manager, seed loader, import/export
lib/ui/          # search screen, source manager, book detail, settings, health
test/            # unit + widget tests + fixtures
assets/seed_sources.yaml
.github/workflows/
README.md        # build/run/install instructions per platform, incl. unsigned-build caveats
DECISIONS.md
```

## 12. Acceptance criteria (definition of done)

1. `flutter test` and `flutter analyze` pass in CI.
2. App launches with the 147 seeded sources; health screen shows per-source status.
3. A search for a common word returns results from multiple sources well under 60s, streamed progressively; a deliberately dead source shows `down`/`degraded` without breaking the query.
4. Adding a URL auto-detects the platform (verify with at least one calibre CS URL and one Calibre-Web URL).
5. Pushing a `v*` tag produces APK + Windows + macOS artifacts on a draft GitHub Release.
6. Digest sources (`109.91.131.57:9000`, `98.237.146.134:8081`) work once credentials are entered; the app handles a 401 gracefully before that.
7. README documents how to build/run/install on all three platforms, including unsigned-build caveats.

## 13. Out of scope (v1)

In-app ebook reading, send-to-device, shelf sync, cross-device sync, user accounts, offline full-library browsing.

## 14. Known gotchas (from field investigation — do not re-discover these)

- Calibre CS search puts the query in the **path** (`/opds/search/<term>`); Calibre-Web uses a **query param** (`/opds/search?query=<term>`).
- CS paginates at 30/page via `offset`; always follow `rel="next"` from the feed.
- OPDS entries for families A/B expose only the first author and no tags/series — expected.
- `51.159.70.54` is a static splash page (no API) — excluded from the seed; if a user adds it, fingerprinting must mark it `unsupported`.
- Many seed hosts are slow or intermittent — never block the UI on one source.
- No source has CORS headers; keep the fetch layer abstracted in case a web build is added later.

Start by scaffolding the repo, then implement adapters + fingerprinting with tests first, then the UI, then CI. When done, run the full test suite locally equivalent to CI and summarize what was built in DECISIONS.md.