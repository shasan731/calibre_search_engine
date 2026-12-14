import 'models.dart';

enum BookSort { relevance, title, author, newest }

class BookGroup {
  const BookGroup(this.primary, this.copies);
  final UnifiedBook primary;
  final List<UnifiedBook> copies;
  int get extraCopies => copies.length - 1;
}

List<BookGroup> arrangeBooks(
  List<UnifiedBook> books, {
  required String query,
  bool groupCopies = true,
  String? sourceId,
  String? format,
  BookSort sort = BookSort.relevance,
}) {
  final filtered = books.where((book) {
    if (sourceId != null && book.sourceId != sourceId) return false;
    if (format != null &&
        !book.formats.any((f) => f.format.toLowerCase() == format)) {
      return false;
    }
    return true;
  });
  final groups = <BookGroup>[];
  final indices = <String, int>{};
  for (final book in filtered) {
    final key = book.dedupeKey;
    final index = groupCopies ? indices[key] : null;
    if (index == null) {
      indices[key] = groups.length;
      groups.add(BookGroup(book, [book]));
    } else {
      final previous = groups[index];
      final copies = [...previous.copies, book];
      groups[index] = BookGroup(_bestCopy(copies), copies);
    }
  }
  final needle = query.trim().toLowerCase();
  groups.sort((a, b) {
    final left = a.primary, right = b.primary;
    final comparison = switch (sort) {
      BookSort.title =>
        left.title.toLowerCase().compareTo(right.title.toLowerCase()),
      BookSort.author => (left.authors.firstOrNull ?? '')
          .toLowerCase()
          .compareTo((right.authors.firstOrNull ?? '').toLowerCase()),
      BookSort.newest =>
        (right.publishedDate ?? '').compareTo(left.publishedDate ?? ''),
      BookSort.relevance => _rank(right, needle).compareTo(_rank(left, needle)),
    };
    return comparison != 0
        ? comparison
        : left.title.toLowerCase().compareTo(right.title.toLowerCase());
  });
  return groups;
}

UnifiedBook _bestCopy(List<UnifiedBook> copies) {
  final sorted = [...copies]
    ..sort((a, b) => _quality(b).compareTo(_quality(a)));
  return sorted.first;
}

int _quality(UnifiedBook book) =>
    (book.coverUrl != null ? 4 : 0) +
    (book.description != null ? 2 : 0) +
    (book.formats.any((f) => f.format.toLowerCase() == 'epub') ? 2 : 0) +
    book.formats.length;

int _rank(UnifiedBook book, String query) {
  if (query.isEmpty) return 0;
  final title = book.title.toLowerCase();
  final author = book.authors.join(' ').toLowerCase();
  if (title == query) return 100;
  if (title.startsWith(query)) return 80;
  if (title.contains(query)) return 60;
  if (author.contains(query)) return 40;
  return 0;
}
