# Unified Calibre Search — Reverse-Engineering Specification

**Date:** 2026-12-13 · **Scope:** 148 working endpoints from the provided list (318 unique URLs probed; 169 dead, 1 broken-502, 148 working)
**Method:** Live probing with curl (TLS verification skipped for self-signed certs). Every claim below was verified against live servers; exact evidence (feeds, headers, page fragments) is preserved in `calibre-check/`.

---

## 1. Platform identification — what is actually running

Three distinct interface families were found, plus edge cases:

| Family | Count | Fingerprint (verified signals) |
|---|---|---|
| **A. Calibre Content Server (native calibre)** | 112 | `Server: calibre X.Y.Z` header (versions 7.21–9.20 observed); page title `calibre`; `calibre.appcache` manifest; `/mobile` route; `/opds` Atom feed |
| **B. Calibre-Web / Calibre-Web Automated (CWA)** | 28 | Title `Calibre-Web | Books` (or `Calibre-Web Automated | Books (N)`, or custom instance name); `/login` with `csrf_token`; OPDS feed branded `github.com/janeczku/calibre-web`; `/opds/osd` OpenSearch descriptor |
| **C. Custom Flask app** | 1 | `http://50.70.209.108:5000/` — waitress server; `/api/books` JSON endpoint; epubjs reader UI |
| **D. Static splash page** | 1 | `http://51.159.70.54/` — Apache serving a page with only `<img src="calibre.jpg">`. **Not searchable** — no library interface at all |
| Edge cases | ~6 | Digest-auth servers, OPDS 404/500/301, intermittent hosts (details in §3.4) |

No Kavita, Komga, or other platforms were found in the current set — but the adapter design in §6 accommodates them.

**Full per-link breakdown:** see `per-link-inventory.md` (every URL with version, OPDS status, auth notes).

---

## 2. Search & discovery mechanisms (verified live)

### 2.1 Family A — Calibre Content Server

**OPDS catalog root:** `GET /opds` → Atom feed (`application/atom+xml`) containing:
- Navigation entries ("By Newest", "By Title", "By Authors", "By Languages", "By Publisher", "By Tags") pointing at `/opds/navcatalog/<hex-encoded-label>` (labels are hex strings, e.g. `4f6e6577657374` = "Newest")
- **Search template link:** `<link rel="search" href="/opds/search/{searchTerms}?library_id=library"/>`
- Multi-library support via `library_id` query param (observed values: `library`, `Calibre_Library`)

**Search:** `GET /opds/search/<URL-encoded query>` — note the query is a **path segment**, not a query param. Response is an Atom feed of matching books.

**Entry structure (verified):**
```xml
<entry>
  <title>Economics in One Lesson</title>
  <author><name>Henry Hazlitt</name></author>
  <id>urn:uuid:22d000e6-...</id>
  <updated>...</updated> <published>...</published>
  <dc:date>2008-03-03T14:44:42+00:00</dc:date>   <!-- original pub date -->
  <link type="application/epub+zip" href="/get/epub/3/library"
        rel="http://opds-spec.org/acquisition" length="1040523" mtime="..."/>
  <link type="image/jpeg" href="/get/cover/3/library" rel="http://opds-spec.org/image"/>
  <link type="image/jpeg" href="/get/thumb/3/library" rel="http://opds-spec.org/thumbnail"/>
</entry>
```

URL patterns: download `/get/<format>/<book_id>/<library_id>`, cover `/get/cover/<book_id>/<library_id>`, thumbnail `/get/thumb/<book_id>/<library_id>`.

**Pagination:** 30 entries per page; `offset` query param; feed carries `rel="first"`, `rel="last"`, `rel="next"` links (verified: `offset=0` … `offset=2430` on a large library).

**Auth:** most instances are open. Two (`109.91.131.57:9000`, `98.237.146.134:8081`) return `401` with `WWW-Authenticate: Digest realm="calibre", algorithm=MD5, qop=auth` — HTTP Digest auth; `/opds` and `/mobile` both gated.

**Web UI note:** the HTML index page (`/`) embeds the *entire* library as client-side JS data (3–4 MB pages observed) and does client-side search. Not suitable for server-side aggregation — use the OPDS endpoint.

### 2.2 Family B — Calibre-Web (incl. CWA)

**OPDS catalog root:** `GET /opds` → Atom navigation feed: "Alphabetical Books" (`/opds/books`), "Recently Added" (`/opds/new`), "Shelves" (`/opds/shelfindex`).

**Search:** `GET /opds/search?query=<term>` — query is a **query parameter** (opposite of family A). Also advertised via OpenSearch descriptor at `/opds/osd`:
```xml
<Url type="application/atom+xml" template="/opds/search?query={searchTerms}"/>
<Url type="text/html"            template="/opds/search/{searchTerms}"/>
```

**Entry structure (verified):**
```xml
<entry>
  <title>中庸</title>
  <id>urn:uuid:905d7ca5-...</id>
  <updated>...</updated> <published>...</published>
  <author><name>未知</name></author>
  <dcterms:language>zho</dcterms:language>
  <link type="image/jpeg" href="/opds/cover/33" rel="http://opds-spec.org/image"/>
  <link rel="http://opds-spec.org/acquisition" href="/opds/download/33/epub/"
        length="19016" title="EPUB" mtime="..." type="application/epub+zip"/>
</entry>
```

URL patterns: cover `/opds/cover/<book_id>`, download `/opds/download/<book_id>/<format>/`. HTML equivalents also exist: `/book/<id>` (detail), `/download/<id>/<format>`, `/cover/<id>/0` (verified 200 image/jpeg).

**Pagination:** OPDS feeds paginate with `offset` (same convention as OPDS spec); alphabetical browse is by letter subsections (`/opds/books/letter/<x>`).

**Auth:** `POST /login` with form fields `csrf_token` (hidden, must be scraped from `GET /login`), `username`, `password`, `remember_me`, session cookie afterwards. **Anonymous access is enabled on all 28 tested instances** (book list, OPDS, and OPDS search all return 200 without login) — but keep the login adapter available in case future instances restrict anonymous access.

**HTML search:** `GET /search?query=...` → **302 redirect** to `/search/stored/?query=...`; results render server-side but the page is session/CSRF-sensitive and slower than OPDS. OPDS is the recommended path. `/advsearch` exists (200) for structured queries.

### 2.3 Family C — custom Flask app

`http://50.70.209.108:5000/api/books` returns a **JSON array of the whole library** (813 books) with fields:
`authors` (array), `comments` (HTML), `formats`, `has_cover`, `id`, `pubdate`, `series`, `series_index`, `tags`, `title`.

**No server-side search** — `?search=`, `?q=`, `?title=`, `?query=` all return the full 813-book list (filtering happens client-side in its JS). Adapter must fetch-all + filter locally. Cover `/cover/<id>`, download `/download/<id>/<format>` (confirmed in page JS).

---

## 3. Auth, rate limits & edge cases

### 3.1 Authentication
- **Family A:** either open, or HTTP **Digest** (MD5) — 2 instances. Use digest-capable clients (`curl --digest -u user:pass`).
- **Family B:** optional form login with CSRF token; all current instances allow anonymous reads.
- **Family C:** open.

### 3.2 CORS — important architectural constraint
**No instance sends `Access-Control-Allow-Origin`** (verified on CS and CW representatives). A browser-based search UI therefore **cannot call these endpoints directly** — the unified search app must run a small **server-side proxy/fetcher** (needed anyway for auth, TLS exceptions, and normalization).

### 3.3 TLS
Several `https://` endpoints use **self-signed certificates** (e.g. `https://217.154.62.80/`, `https://119.28.17.177:8083/`, `https://124.222.239.22/`). Config must support `verify_tls: false` per source (pinned at source level, not globally).

### 3.4 Failure modes observed
| Pattern | Examples | Handling |
|---|---|---|
| OPDS 404 "Library not found" | `96.45.65.2:8080` (calibre 6.3.0, library misconfigured) | mark source degraded; try `/mobile` fallback |
| OPDS 500 | `97.81.105.192:18080` (calibre 7.21.0) | retry once; report partial failure |
| 301 on `/opds` | `45.33.23.43` → `/opds/` (nginx) | follow redirects (≤3) |
| Intermittent hosts | `24.108.209.31:9999`, `98.32.140.36:8090`, `217.160.189.150:8081`, `45.136.229.198:8083` | retry with backoff; circuit-breaker per source |
| Reverse proxies (nginx/Apache) fronting calibre | `188.154.41.8`, `46.29.166.71:9090`, `51.159.70.54` | fingerprint through proxy; proxy may add redirects/timeouts |
| Static splash, no API | `51.159.70.54` | classify `unsupported`, exclude from search, report as such |

### 3.5 Rate limits
No `Retry-After`, rate-limit headers, or throttling observed on any instance during probing (hundreds of requests). Assume **none enforced**, but keep per-source concurrency ≤ 2 and a token bucket (e.g. 5 req/s) as a safety default — these are home-server boxes and can be slow (observed 10–25 s responses on flaky hosts).

---

## 4. Unified target data model

```jsonc
{
  "source_id": "string",          // config key of the library source
  "source_name": "string",        // human label
  "platform": "calibre-cs | calibre-web | custom-json | opds-generic | unknown",
  "id": "string",                 // source-scoped stable id (urn:uuid:... or book id)
  "title": "string",
  "authors": ["string"],          // Families A/B OPDS expose only first author; see note
  "series": "string | null",
  "series_index": "number | null",
  "tags": ["string"],
  "publisher": "string | null",
  "language": "string | null",    // 3-letter code when present (dcterms:language)
  "published_date": "string | null",  // dc:date (A) / published (B)
  "updated_date": "string | null",
  "description": "string | null", // HTML-stripped (Family C comments)
  "formats": [                    // download options
    { "format": "epub", "url": "string", "size_bytes": 1040523, "mtime": "string | null" }
  ],
  "cover_url": "string | null",
  "thumbnail_url": "string | null",
  "detail_url": "string | null",  // human-facing page on the source
  "download_url": "string | null" // preferred format (epub > pdf > others)
}
```

**Field mapping:**

| Unified field | Family A (CS OPDS) | Family B (CW OPDS) | Family C (JSON) |
|---|---|---|---|
| id | `<id>urn:uuid:…</id>` | `<id>urn:uuid:…</id>` | `id` |
| title | `<title>` | `<title>` | `title` |
| authors | `<author><name>` (**first only**) | `<author><name>` (**first only**) | `authors[]` (full) |
| published/updated | `dc:date`, `published`, `updated` | `published`, `updated` | `pubdate` |
| language | — (available via navcatalog facet) | `dcterms:language` | — |
| tags/series/publisher | **not in OPDS entries** (only via navcatalog browse or HTML embed) | not in OPDS entries | `tags[]`, `series`, `series_index` |
| formats | `<link rel=acquisition>` → `/get/<fmt>/<id>/<lib>` | `<link rel=acquisition>` → `/opds/download/<id>/<fmt>/` | `formats` + `/download/<id>/<fmt>` |
| cover/thumbnail | `/get/cover/<id>/<lib>`, `/get/thumb/<id>/<lib>` | `/opds/cover/<id>` | `/cover/<id>` |
| detail_url | none (UI is client-side) | `/book/<id>` | its UI |

**Known gaps to design around:**
1. Families A & B OPDS entries expose only the **first author** and **no tags/series/publisher**. For richer metadata, Family A can be enriched by scraping the embedded JSON in `/` (heavy, 3–4 MB), and CW has `/book/<id>` pages. Recommend: return OPDS-level metadata in search results, fetch enrichment lazily only when a user opens a detail view.
2. Family C gives full metadata but requires fetch-all-then-filter (813 books ≈ fine; warn above ~10k).

---

## 5. Query interface (unified search API)

```
POST /api/search
{ "q": "dune", "sources": ["optional", "filter", "by", "source_id"], "page": 1, "limit": 30 }

→ { "results": [UnifiedBook, ...], "sources_status": { "<source_id>": "ok|degraded|error: <reason>" }, "total_per_source": {...} }
```

Semantics: fan-out to all enabled sources in parallel (per-source concurrency cap 2, overall timeout ~20 s), **partial success** — one dead source never fails the query; its status is reported. Results merged, optionally deduplicated by (title, authors[0]), sorted by relevance/recency per source.

---

## 6. Extensible connector/adapter architecture

```
SourceConfig ──> Fingerprinter ──> AdapterRegistry ──> Adapter (interface)
                                        │                    │
                                   capability flags    search() / getBook() /
                                                       downloadUrl() / healthCheck()
```

### 6.1 Adapter interface (minimum contract)
```ts
interface Adapter {
  id: string;                          // "calibre-cs" | "calibre-web" | "custom-json" | "opds-generic"
  fingerprint(): Promise<Fingerprint>; // classify + capability flags
  search(query: string, page: number): Promise<{ books: UnifiedBook[]; hasNext: boolean }>;
  getBook(id: string): Promise<UnifiedBook | null>;   // enrichment, optional
  downloadUrl(book: UnifiedBook, format?: string): string | null;
  healthCheck(): Promise<"ok" | "degraded" | "down">;
}
interface Fingerprint {
  platform: string;
  version?: string;                    // e.g. "calibre 9.20.0"
  capabilities: { opds: boolean; opds_search: boolean; json_api: boolean;
                auth_required: boolean; auth_kind?: "digest" | "form-csrf" | "none";
                pagination: "offset" | "page" | "none";
                search_param_style: "path" | "query" | "local-filter"; };
}
```

### 6.2 Fingerprinting / capability detection (the rules actually used in this audit)
1. `GET /` → read `Server` header, `<title>`, `calibre.appcache` marker.
2. `Server: calibre *` **or** appcache marker → **calibre-cs**; probe `/opds`: 200+atom ⇒ OPDS adapter; 401 ⇒ digest-auth variant; 404/500 ⇒ degraded (try `/mobile`).
3. Title contains `Calibre-Web` **or** `/login` returns 200 with `csrf_token` ⇒ **calibre-web**; probe `/opds` + `/opds/osd` ⇒ OPDS adapter with `query=` param.
4. `/api/books` (or any `/api/*`) returns JSON array ⇒ **custom-json**; detect whether server-side filtering works (send a test query, compare counts) → if not, local-filter mode.
5. `/opds` returns Atom but doesn't match 2/3 ⇒ **opds-generic**: parse the `rel="search"` template link and substitute `{searchTerms}` — works for any OPDS v1/v2 server (Kavita, Komga, etc. would land here or get dedicated adapters later).
6. None of the above ⇒ **unknown**: health-check only, exclude from search, report `unsupported`.

### 6.3 Per-source configuration schema
```yaml
sources:
  - id: example-lib
    url: "http://198.58.112.110:8080/"
    adapter: auto            # or explicit: calibre-cs | calibre-web | custom-json | opds-generic | disabled
    auth:
      kind: none             # none | digest | form-csrf
      username: null
      password_env: LIB_X_PASSWORD   # secrets via env, never in config
    verify_tls: true         # false for self-signed
    timeout_ms: 20000
    rate_limit: { max_concurrency: 2, rps: 5 }
    retry: { attempts: 2, backoff_ms: 1000 }
    enabled: true
    priority: 10             # merge ordering
```

### 6.4 Graceful degradation & unknown endpoints
- Every source gets a **circuit breaker** (N consecutive failures ⇒ open for T, then half-open probe).
- Search always returns **partial results + per-source status**; never a single global failure.
- Unknown/new URLs are fingerprinted at registration time; if no adapter matches, the source is registered as `unsupported` with a health check and a log line telling the operator what was seen (headers/title) so a new adapter can be written.
- OPDS-generic fallback covers any future OPDS-conformant server without new code (search template substitution, `rel="next"` pagination, acquisition-link parsing).

---

## 7. Ambiguities & probes needed for endpoints not yet shared

1. **Kavita / Komga / CWA-specific builds:** none appeared in this set (CWA behaves identically to CW). If future links include them, probe `/api`, `/opds`, `/healthcheck` (Kavita) and `/api/v1` (Komga) — both have richer JSON APIs than OPDS and would warrant dedicated adapters.
2. **Authors beyond first:** verify whether any instance exposes multi-author in OPDS (none did here). If full author lists matter, we need the `/book/<id>` (CW) or embedded-JSON (CS) enrichment path — confirm acceptable latency.
3. **Search relevance semantics:** calibre CS search matches title/author/tags/publisher internally, but the feed doesn't expose match scores. Decide whether client-side re-ranking is wanted.
4. **Credentials for Digest instances** (`109.91.131.57:9000`, `98.237.146.134:8081`): need username/password to confirm search works post-auth.
5. **Anonymous-write / session behavior:** not needed for search, but if future features (shelves, send-to-device) are wanted, CW's CSRF+session flow must be implemented per instance.
6. **Rate-limit unknowns:** no limits observed, but home servers vary — recommend the default token bucket and adaptive backoff until proven otherwise.
7. **The 170 dead/broken URLs** from the first audit may come back online; the fingerprinter should re-run on schedule and auto-upgrade `unsupported`/`down` sources when they return.
