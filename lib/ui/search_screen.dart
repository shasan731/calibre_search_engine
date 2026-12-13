import 'package:flutter/material.dart';

import '../app_controller.dart';
import 'book_detail.dart';
import 'source_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.controller});
  final AppController controller;
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final query = TextEditingController();
  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) {
          final controller = widget.controller;
          return Scaffold(
            appBar: AppBar(
              title: const Text('Calibre Search'),
              actions: [
                IconButton(
                  tooltip: 'Sources',
                  icon: const Icon(Icons.dns_outlined),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SourceScreen(controller: controller),
                    ),
                  ),
                ),
              ],
            ),
            body: controller.loading
                ? const Center(child: CircularProgressIndicator())
                : controller.initializationError != null
                    ? Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.error_outline, size: 52),
                                const SizedBox(height: 16),
                                Text(
                                  controller.initializationError!,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 16),
                                FilledButton.icon(
                                  onPressed: controller.reset,
                                  icon: const Icon(Icons.restore),
                                  label: const Text('Restore bundled sources'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: SearchBar(
                              controller: query,
                              hintText: 'Title, author, tag…',
                              leading: const Icon(Icons.search),
                              trailing: [
                                IconButton(
                                  icon: const Icon(Icons.arrow_forward),
                                  onPressed: () =>
                                      controller.search(query.text),
                                ),
                              ],
                              onSubmitted: controller.search,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              children: [
                                Text(
                                  '${controller.results.length} books · ${controller.statuses.values.where((s) => s.name == 'ok').length}/${controller.sources.where((s) => s.enabled).length} sources responded',
                                ),
                                const Spacer(),
                                const Text('Dedupe'),
                                Switch(
                                  value: controller.dedupe,
                                  onChanged: controller.setDedupe,
                                ),
                              ],
                            ),
                          ),
                          if (controller.searching)
                            const LinearProgressIndicator(),
                          Expanded(
                            child: controller.results.isEmpty &&
                                    !controller.searching
                                ? const Center(
                                    child: Text(
                                        'Search across all enabled libraries'),
                                  )
                                : ListView.builder(
                                    itemCount: controller.results.length,
                                    itemBuilder: (_, index) {
                                      final book = controller.results[index];
                                      return ListTile(
                                        leading: book.thumbnailUrl == null
                                            ? const SizedBox(
                                                width: 44,
                                                child: Icon(Icons.menu_book,
                                                    size: 32),
                                              )
                                            : Image.network(
                                                book.thumbnailUrl!,
                                                width: 44,
                                                errorBuilder: (_, __, ___) =>
                                                    const Icon(Icons.menu_book),
                                              ),
                                        title: Text(book.title),
                                        subtitle: Text(
                                          '${book.authors.join(', ')}  ·  ${book.sourceName}',
                                        ),
                                        trailing: book.formats.isEmpty
                                            ? null
                                            : Text(
                                                book.formats
                                                    .map((f) =>
                                                        f.format.toUpperCase())
                                                    .join(' · '),
                                              ),
                                        onTap: () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                BookDetail(book: book),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
          );
        },
      );
}
