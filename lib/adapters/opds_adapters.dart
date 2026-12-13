import '../core/http_service.dart';
import '../core/models.dart';
import 'adapter.dart';
import 'opds_parser.dart';

class OpdsAdapter implements Adapter {
  OpdsAdapter(this.source, this.http, this.platform, {this.searchTemplate});
  final SourceConfig source;
  final HttpService http;
  final PlatformKind platform;
  final String? searchTemplate;
  final OpdsParser parser = OpdsParser();
  @override
  String get id => platform.name;
  @override
  Future<UnifiedBook?> getBook(String id) async => null;
  Uri _searchUri(String query) {
    final base = Uri.parse(source.url);
    if (platform == PlatformKind.calibreCs)
      return base.resolve('opds/search/${Uri.encodeComponent(query)}');
    if (platform == PlatformKind.calibreWeb)
      return base
          .resolve('opds/search')
          .replace(queryParameters: {'query': query});
    final template = searchTemplate;
    if (template == null)
      throw StateError('Generic OPDS source has no search template');
    return Uri.parse(
      template.replaceAll('{searchTerms}', Uri.encodeComponent(query)),
    );
  }

  @override
  Future<SearchPage> search(String query, {String? pageUrl}) async {
    final uri = pageUrl == null ? _searchUri(query) : Uri.parse(pageUrl);
    final result = await http.get(source, uri);
    return parser.parse(result.body, source, platform, result.uri);
  }

  @override
  Future<SourceHealth> healthCheck() async {
    try {
      await http.get(source, Uri.parse(source.url).resolve('opds'));
      return SourceHealth.ok;
    } catch (_) {
      return SourceHealth.down;
    }
  }
}
