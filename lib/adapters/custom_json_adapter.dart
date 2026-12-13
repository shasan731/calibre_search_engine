import 'dart:convert';

import '../core/http_service.dart';
import '../core/models.dart';
import 'adapter.dart';

class CustomJsonAdapter implements Adapter {
  CustomJsonAdapter(this.source, this.http);
  final SourceConfig source;
  final HttpService http;
  List<Map<String, dynamic>>? _cache;
  @override
  String get id => 'custom-json';
  @override
  Future<UnifiedBook?> getBook(String id) async => null;
  Future<List<Map<String, dynamic>>> _all() async {
    if (_cache != null) return _cache!;
    final result = await http.get(
      source,
      Uri.parse(source.url).resolve('api/books'),
    );
    _cache = (jsonDecode(result.body) as List)
        .cast<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList();
    return _cache!;
  }

  @override
  Future<SearchPage> search(String query, {String? pageUrl}) async {
    final q = query.toLowerCase();
    final base = Uri.parse(source.url);
    final matches = (await _all())
        .where(
          (b) => [
            b['title'],
            b['series'],
            ...(b['authors'] as List? ?? []),
            ...(b['tags'] as List? ?? []),
          ].whereType<Object>().any((v) => '$v'.toLowerCase().contains(q)),
        )
        .map((b) {
          final id = '${b['id']}';
          final formats = (b['formats'] as List? ?? [])
              .map((f) => '$f'.toLowerCase())
              .map(
                (f) => BookFormat(
                  format: f,
                  url: base.resolve('download/$id/$f').toString(),
                ),
              )
              .toList();
          final comments = '${b['comments'] ?? ''}'
              .replaceAll(RegExp('<[^>]*>'), ' ')
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();
          return UnifiedBook(
            sourceId: source.id,
            sourceName: source.displayName,
            platform: PlatformKind.customJson,
            id: id,
            title: '${b['title'] ?? 'Untitled'}',
            authors: (b['authors'] as List? ?? []).map((e) => '$e').toList(),
            series: b['series'] as String?,
            seriesIndex: (b['series_index'] as num?)?.toDouble(),
            tags: (b['tags'] as List? ?? []).map((e) => '$e').toList(),
            publishedDate: b['pubdate'] as String?,
            description: comments.isEmpty ? null : comments,
            formats: formats,
            coverUrl: b['has_cover'] == true
                ? base.resolve('cover/$id').toString()
                : null,
            detailUrl: source.url,
          );
        })
        .take(100)
        .toList();
    return SearchPage(matches);
  }

  @override
  Future<SourceHealth> healthCheck() async {
    try {
      await _all();
      return SourceHealth.ok;
    } catch (_) {
      return SourceHealth.down;
    }
  }
}
