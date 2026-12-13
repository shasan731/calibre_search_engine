import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:calibre_search_engine/adapters/registry.dart';
import 'package:calibre_search_engine/core/http_service.dart';
import 'package:calibre_search_engine/core/models.dart';
import 'package:calibre_search_engine/core/search_coordinator.dart';

void main() {
  test('returns partial success when another source fails', () async {
    final client = MockClient(
      (r) async => r.url.host == 'good.test'
          ? http.Response(
              '<?xml version="1.0"?><feed xmlns="http://www.w3.org/2005/Atom"><entry><title>Dune</title><id>1</id></entry></feed>',
              200,
            )
          : http.Response('no', 500),
    );
    final sources = [
      const SourceConfig(
        id: 'good',
        url: 'http://good.test/',
        platformHint: 'calibre-cs',
      ),
      const SourceConfig(
        id: 'bad',
        url: 'http://bad.test/',
        platformHint: 'calibre-cs',
      ),
    ];
    final batches = await SearchCoordinator(
      AdapterRegistry(PackageHttpService(client)),
    ).search('dune', sources).toList();
    expect(batches.expand((b) => b.books).single.title, 'Dune');
    expect(batches.any((b) => b.health == SourceHealth.down), true);
  });
}
