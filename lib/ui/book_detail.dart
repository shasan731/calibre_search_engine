import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/models.dart';

class BookDetail extends StatelessWidget {
  const BookDetail({super.key, required this.book, this.copies = const []});
  final UnifiedBook book;
  final List<UnifiedBook> copies;

  Future<void> _open(BuildContext context, String url) async {
    final opened =
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Could not open this link. The library may be offline.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final editions = copies.isEmpty ? [book] : copies;
    return Scaffold(
      appBar: AppBar(title: const Text('Book details')),
      body: Center(
          child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Wrap(
              spacing: 24,
              runSpacing: 20,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  width: 150,
                  height: 220,
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: book.coverUrl == null
                      ? const Icon(Icons.menu_book_outlined, size: 72)
                      : Image.network(book.coverUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              const Icon(Icons.menu_book_outlined, size: 72)),
                ),
                SizedBox(
                    width: 380,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(book.title,
                            style: Theme.of(context).textTheme.headlineMedium),
                        const SizedBox(height: 8),
                        Text(
                            book.authors.isEmpty
                                ? 'Author unknown'
                                : book.authors.join(', '),
                            style: Theme.of(context).textTheme.titleMedium),
                        if (book.series != null)
                          Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                  '${book.series}${book.seriesIndex == null ? '' : ' · Book ${book.seriesIndex}'}')),
                        if (book.publishedDate != null)
                          Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text('Published ${book.publishedDate}')),
                        const SizedBox(height: 12),
                        Text(
                            '${editions.length} ${editions.length == 1 ? 'library copy' : 'library copies'}'),
                      ],
                    )),
              ]),
          if (book.description != null && book.description!.isNotEmpty) ...[
            const SizedBox(height: 28),
            Text('About this book',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(book.description!),
          ],
          const SizedBox(height: 28),
          Text('Available copies',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final edition in editions)
            Card(
                child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(edition.sourceName,
                        style: Theme.of(context).textTheme.titleMedium),
                    if (edition.formats.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                            'No downloadable formats listed by this library.'),
                      ),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final format in edition.formats)
                        FilledButton.tonalIcon(
                          onPressed: () => _open(context, format.url),
                          icon: const Icon(Icons.download_outlined),
                          label: Text(
                              '${format.format.toUpperCase()}${format.sizeBytes == null ? '' : ' · ${_size(format.sizeBytes!)}'}'),
                        ),
                      if (edition.detailUrl != null)
                        OutlinedButton.icon(
                          onPressed: () => _open(context, edition.detailUrl!),
                          icon: const Icon(Icons.open_in_new),
                          label: const Text('Open library page'),
                        ),
                    ]),
                  ]),
            )),
        ]),
      )),
    );
  }

  String _size(int bytes) => bytes >= 1048576
      ? '${(bytes / 1048576).toStringAsFixed(1)} MB'
      : '${(bytes / 1024).toStringAsFixed(0)} KB';
}
