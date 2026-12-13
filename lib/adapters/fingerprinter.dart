import '../core/http_service.dart';
import '../core/models.dart';
import 'opds_parser.dart';

class Fingerprinter {
  Fingerprinter(this.http);
  final HttpService http;
  Future<Fingerprint> inspect(SourceConfig source) async {
    HttpResult? root, opds;
    try {
      root = await http.get(source, Uri.parse(source.url));
    } catch (_) {}
    final server = root?.headers['server'] ?? '';
    final body = root?.body ?? '';
    final calibreCs =
        server.toLowerCase().contains('calibre') ||
        body.contains('calibre.appcache');
    try {
      opds = await http.get(source, Uri.parse(source.url).resolve('opds'));
    } catch (e) {
      if (calibreCs)
        return Fingerprint(
          PlatformKind.calibreCs,
          authRequired: '$e'.contains('Credentials'),
          degraded: true,
          observation: '$e',
        );
    }
    if (calibreCs)
      return Fingerprint(
        PlatformKind.calibreCs,
        version: server,
        degraded: opds == null,
      );
    final isWeb =
        body.toLowerCase().contains('calibre-web') ||
        (opds?.body.contains('janeczku/calibre-web') ?? false);
    if (isWeb) return const Fingerprint(PlatformKind.calibreWeb);
    try {
      final api = await http.get(
        source,
        Uri.parse(source.url).resolve('api/books'),
      );
      if (api.body.trimLeft().startsWith('['))
        return const Fingerprint(PlatformKind.customJson);
    } catch (_) {}
    if (opds != null && opds.body.contains('<feed')) {
      return Fingerprint(
        PlatformKind.opdsGeneric,
        searchTemplate: OpdsParser().searchTemplate(opds.body, opds.uri),
      );
    }
    return Fingerprint(
      PlatformKind.unknown,
      observation: 'server=$server title=${_title(body)}',
    );
  }

  String _title(String body) =>
      RegExp(
        r'<title[^>]*>(.*?)</title>',
        caseSensitive: false,
      ).firstMatch(body)?.group(1) ??
      '';
}
