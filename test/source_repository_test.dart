import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:calibre_search_engine/sources/source_repository.dart';

void main() {
  test('bundled seed file contains all 147 usable sources', () {
    final text = File('assets/seed_sources.yaml').readAsStringSync();
    final sources = SourceRepository.parseSeedYaml(text);

    expect(sources, hasLength(147));
    expect(sources.map((source) => source.id).toSet(), hasLength(147));
    expect(sources.every((source) => source.enabled), isTrue);
    expect(
      sources.every((source) {
        final uri = Uri.tryParse(source.url);
        return uri != null && uri.hasScheme && uri.host.isNotEmpty;
      }),
      isTrue,
    );
    expect(
      sources.any((source) => source.platformHint == 'calibre-cs'),
      isTrue,
    );
    expect(
      sources.any((source) => source.platformHint == 'calibre-web'),
      isTrue,
    );
    expect(
      sources.any((source) => source.platformHint == 'custom-json'),
      isTrue,
    );
  });
}
