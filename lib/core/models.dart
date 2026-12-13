enum PlatformKind { calibreCs, calibreWeb, customJson, opdsGeneric, unknown }

enum SourceHealth {
  idle,
  checking,
  ok,
  degraded,
  down,
  authRequired,
  unsupported,
}

class SourceConfig {
  const SourceConfig({
    required this.id,
    required this.url,
    this.name,
    this.adapter = 'auto',
    this.platformHint = 'unknown',
    this.authKind = 'none',
    this.username,
    this.verifyTls = true,
    this.enabled = true,
    this.timeoutMs = 20000,
  });
  final String id, url, adapter, platformHint, authKind;
  final String? name, username;
  final bool verifyTls, enabled;
  final int timeoutMs;
  String get displayName =>
      name?.trim().isNotEmpty == true ? name! : Uri.parse(url).authority;
  SourceConfig copyWith({
    String? name,
    String? adapter,
    String? authKind,
    String? username,
    bool? verifyTls,
    bool? enabled,
    int? timeoutMs,
  }) =>
      SourceConfig(
        id: id,
        url: url,
        name: name ?? this.name,
        adapter: adapter ?? this.adapter,
        platformHint: platformHint,
        authKind: authKind ?? this.authKind,
        username: username ?? this.username,
        verifyTls: verifyTls ?? this.verifyTls,
        enabled: enabled ?? this.enabled,
        timeoutMs: timeoutMs ?? this.timeoutMs,
      );
  Map<String, Object?> toJson() => {
        'id': id,
        'url': url,
        'name': name,
        'adapter': adapter,
        'platform_hint': platformHint,
        'auth_kind': authKind,
        'username': username,
        'verify_tls': verifyTls,
        'enabled': enabled,
        'timeout_ms': timeoutMs,
      };
  factory SourceConfig.fromMap(Map map) => SourceConfig(
        id: '${map['id']}',
        url: '${map['url']}',
        name: map['name'] as String?,
        adapter: '${map['adapter'] ?? 'auto'}',
        platformHint: '${map['platform_hint'] ?? 'unknown'}',
        authKind: '${map['auth_kind'] ?? 'none'}',
        username: map['username'] as String?,
        verifyTls: map['verify_tls'] != false,
        enabled: map['enabled'] != false,
        timeoutMs: (map['timeout_ms'] as num?)?.toInt() ?? 20000,
      );
}

class BookFormat {
  const BookFormat({
    required this.format,
    required this.url,
    this.sizeBytes,
    this.mtime,
  });
  final String format, url;
  final int? sizeBytes;
  final String? mtime;
}

class UnifiedBook {
  const UnifiedBook({
    required this.sourceId,
    required this.sourceName,
    required this.platform,
    required this.id,
    required this.title,
    this.authors = const [],
    this.series,
    this.seriesIndex,
    this.tags = const [],
    this.publisher,
    this.language,
    this.publishedDate,
    this.updatedDate,
    this.description,
    this.formats = const [],
    this.coverUrl,
    this.thumbnailUrl,
    this.detailUrl,
  });
  final String sourceId, sourceName, id, title;
  final PlatformKind platform;
  final List<String> authors, tags;
  final String? series,
      publisher,
      language,
      publishedDate,
      updatedDate,
      description,
      coverUrl,
      thumbnailUrl,
      detailUrl;
  final double? seriesIndex;
  final List<BookFormat> formats;
  String? get downloadUrl {
    if (formats.isEmpty) return null;
    for (final wanted in ['epub', 'pdf']) {
      for (final item in formats) {
        if (item.format.toLowerCase() == wanted) return item.url;
      }
    }
    return formats.first.url;
  }

  String get dedupeKey =>
      '${title.trim().toLowerCase()}|${authors.firstOrNull?.trim().toLowerCase() ?? ''}';
}

class SearchPage {
  const SearchPage(this.books, {this.nextUrl});
  final List<UnifiedBook> books;
  final String? nextUrl;
  bool get hasNext => nextUrl != null;
}

class Fingerprint {
  const Fingerprint(
    this.platform, {
    this.version,
    this.authRequired = false,
    this.degraded = false,
    this.searchTemplate,
    this.observation,
  });
  final PlatformKind platform;
  final String? version, searchTemplate, observation;
  final bool authRequired, degraded;
}
