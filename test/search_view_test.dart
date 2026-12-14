import 'package:flutter_test/flutter_test.dart';
import 'package:calibre_search_engine/core/models.dart';
import 'package:calibre_search_engine/core/search_view.dart';

void main() {
  UnifiedBook book(String source, String title,
          {List<BookFormat> formats = const [], String? cover}) =>
      UnifiedBook(
          sourceId: source,
          sourceName: source,
          platform: PlatformKind.calibreCs,
          id: '$source-$title',
          title: title,
          authors: const ['An Author'],
          formats: formats,
          coverUrl: cover);

  test('groups copies without discarding alternate formats or libraries', () {
    final books = [
      book('a', 'Dune',
          formats: const [BookFormat(format: 'pdf', url: 'http://a')]),
      book('b', 'Dune',
          cover: 'http://cover',
          formats: const [BookFormat(format: 'epub', url: 'http://b')]),
    ];
    final grouped = arrangeBooks(books, query: 'dune');
    expect(grouped, hasLength(1));
    expect(grouped.single.copies, hasLength(2));
    expect(grouped.single.primary.sourceId, 'b');
    expect(
        arrangeBooks(books, query: 'dune', groupCopies: false), hasLength(2));
    expect(
        arrangeBooks(books, query: 'dune', format: 'pdf')
            .single
            .copies
            .single
            .sourceId,
        'a');
    expect(
        arrangeBooks(books, query: 'dune', sourceId: 'b')
            .single
            .copies
            .single
            .sourceId,
        'b');
  });

  test('ranks exact titles above partial matches', () {
    final books = [book('a', 'Dune Messiah'), book('b', 'Dune')];
    expect(arrangeBooks(books, query: 'Dune').first.primary.title, 'Dune');
  });
}
