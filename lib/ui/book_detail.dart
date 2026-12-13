import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/models.dart';

class BookDetail extends StatelessWidget {
  const BookDetail({super.key, required this.book});
  final UnifiedBook book;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(book.title)),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (book.coverUrl != null)
              Center(
                child: Image.network(
                  book.coverUrl!,
                  height: 280,
                  errorBuilder: (_, __, ___) =>
                      const Icon(Icons.menu_book, size: 100),
                ),
              ),
            const SizedBox(height: 20),
            Text(book.title, style: Theme.of(context).textTheme.headlineMedium),
            Text(
              book.authors.join(', '),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text('Source: ${book.sourceName}'),
            if (book.description != null) ...[
              const SizedBox(height: 16),
              Text(book.description!),
            ],
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              children: [
                for (final f in book.formats)
                  FilledButton.icon(
                    onPressed: () => launchUrl(
                      Uri.parse(f.url),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(Icons.download),
                    label: Text(f.format.toUpperCase()),
                  ),
                if (book.detailUrl != null)
                  OutlinedButton(
                    onPressed: () => launchUrl(
                      Uri.parse(book.detailUrl!),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: const Text('Open library'),
                  ),
              ],
            ),
          ],
        ),
      );
}
