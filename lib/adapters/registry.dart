import '../core/http_service.dart';
import '../core/models.dart';
import 'adapter.dart';
import 'custom_json_adapter.dart';
import 'fingerprinter.dart';
import 'opds_adapters.dart';

class AdapterRegistry {
  AdapterRegistry(this.http);
  final HttpService http;
  Future<Adapter?> forSource(SourceConfig source) async {
    final explicit = source.adapter == 'auto' ? null : source.adapter;
    Fingerprint? fp;
    if (explicit == null && source.platformHint == 'unknown')
      fp = await Fingerprinter(http).inspect(source);
    final kind = explicit ??
        (source.platformHint != 'unknown'
            ? source.platformHint
            : _wire(fp!.platform));
    return switch (kind) {
      'calibre-cs' => OpdsAdapter(source, http, PlatformKind.calibreCs),
      'calibre-web' => OpdsAdapter(source, http, PlatformKind.calibreWeb),
      'custom-json' => CustomJsonAdapter(source, http),
      'opds-generic' => OpdsAdapter(
          source,
          http,
          PlatformKind.opdsGeneric,
          searchTemplate: fp?.searchTemplate,
        ),
      _ => null,
    };
  }

  String _wire(PlatformKind p) => switch (p) {
        PlatformKind.calibreCs => 'calibre-cs',
        PlatformKind.calibreWeb => 'calibre-web',
        PlatformKind.customJson => 'custom-json',
        PlatformKind.opdsGeneric => 'opds-generic',
        PlatformKind.unknown => 'unknown',
      };
}
