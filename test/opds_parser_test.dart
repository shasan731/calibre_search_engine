import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:calibre_search_engine/adapters/opds_parser.dart';
import 'package:calibre_search_engine/core/models.dart';

void main() {
  const source = SourceConfig(
    id: 'test',
    url: 'http://library.test/',
    name: 'Test',
  );
  test('parses Calibre CS metadata, acquisition and next link', () {
    final page = OpdsParser().parse(
      File('test/fixtures/cs_search.xml').readAsStringSync(),
      source,
      PlatformKind.calibreCs,
      Uri.parse(source.url),
    );
    expect(page.books.single.title, 'Dune');
    expect(page.books.single.authors, ['Frank Herbert']);
    expect(page.books.single.formats.single.sizeBytes, 123);
    expect(page.nextUrl, 'http://library.test/opds/search/dune?offset=30');
  });
  test('parses Calibre-Web language and detail URL', () {
    final page = OpdsParser().parse(
      File('test/fixtures/cw_search.xml').readAsStringSync(),
      source,
      PlatformKind.calibreWeb,
      Uri.parse(source.url),
    );
    expect(page.books.single.language, 'eng');
    expect(page.books.single.detailUrl, 'http://library.test/book/42');
    expect(
      page.books.single.downloadUrl,
      'http://library.test/opds/download/42/epub/',
    );
  });
}
