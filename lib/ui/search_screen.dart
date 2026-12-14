import 'package:flutter/material.dart';

import '../app_controller.dart';
import '../core/models.dart';
import '../core/search_view.dart';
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
  String? sourceFilter, formatFilter;
  BookSort sort = BookSort.relevance;

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  void submit() {
    FocusScope.of(context).unfocus();
    setState(() {
      sourceFilter = null;
      formatFilter = null;
    });
    widget.controller.search(query.text);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) {
          final c = widget.controller;
          final enabled = c.sources.where((s) => s.enabled).length;
          final finished = c.statuses.length;
          final failed =
              c.statuses.values.where((s) => s != SourceHealth.ok).length;
          final groups = arrangeBooks(c.results,
              query: c.lastQuery,
              groupCopies: c.dedupe,
              sourceId: sourceFilter,
              format: formatFilter,
              sort: sort);
          return Scaffold(
            appBar: AppBar(
              title: const Text('Book search'),
              actions: [
                IconButton(
                  tooltip: 'Manage libraries',
                  icon: const Icon(Icons.library_books_outlined),
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SourceScreen(controller: c),
                      )),
                ),
              ],
            ),
            body: c.loading
                ? const Center(child: CircularProgressIndicator())
                : c.initializationError != null
                    ? _recovery(c)
                    : Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 980),
                          child: Column(children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Find your next read',
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall),
                                  const SizedBox(height: 4),
                                  Text(
                                      'Search $enabled libraries by title, author, or subject',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium),
                                  const SizedBox(height: 14),
                                  TextField(
                                    controller: query,
                                    autofocus: false,
                                    textInputAction: TextInputAction.search,
                                    onSubmitted: (_) => submit(),
                                    decoration: InputDecoration(
                                      hintText: 'Try a book, author, or topic',
                                      prefixIcon: const Icon(Icons.search),
                                      suffixIcon: IconButton(
                                        tooltip: 'Search libraries',
                                        icon: const Icon(Icons.arrow_forward),
                                        onPressed: submit,
                                      ),
                                      border: const OutlineInputBorder(),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (c.searching || c.loadingMore)
                              const LinearProgressIndicator(),
                            if (c.lastQuery.isNotEmpty) ...[
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 6),
                                child: Row(children: [
                                  Expanded(
                                      child: Text(
                                    c.searching
                                        ? 'Searching… $finished of $enabled libraries checked'
                                        : '${groups.length} ${c.dedupe ? 'titles' : 'copies'} from $finished libraries',
                                    style:
                                        Theme.of(context).textTheme.titleSmall,
                                  )),
                                  if (failed > 0)
                                    TextButton.icon(
                                      onPressed: () =>
                                          _showFailures(context, c),
                                      icon: const Icon(Icons.info_outline,
                                          size: 18),
                                      label: Text('$failed unavailable'),
                                    ),
                                ]),
                              ),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                child: Row(children: [
                                  DropdownButton<String?>(
                                    value: sourceFilter,
                                    hint: const Text('All libraries'),
                                    items: [
                                      const DropdownMenuItem<String?>(
                                          value: null,
                                          child: Text('All libraries')),
                                      ...c.sources
                                          .where((s) => c.results
                                              .any((b) => b.sourceId == s.id))
                                          .map((s) => DropdownMenuItem<String?>(
                                              value: s.id,
                                              child: Text(s.displayName))),
                                    ],
                                    onChanged: (value) =>
                                        setState(() => sourceFilter = value),
                                  ),
                                  const SizedBox(width: 18),
                                  DropdownButton<String?>(
                                    value: formatFilter,
                                    items: const [
                                      DropdownMenuItem<String?>(
                                          value: null,
                                          child: Text('Any format')),
                                      DropdownMenuItem<String?>(
                                          value: 'epub', child: Text('EPUB')),
                                      DropdownMenuItem<String?>(
                                          value: 'pdf', child: Text('PDF')),
                                      DropdownMenuItem<String?>(
                                          value: 'mobi', child: Text('MOBI')),
                                    ],
                                    onChanged: (value) =>
                                        setState(() => formatFilter = value),
                                  ),
                                  const SizedBox(width: 18),
                                  DropdownButton<BookSort>(
                                    value: sort,
                                    items: const [
                                      DropdownMenuItem(
                                          value: BookSort.relevance,
                                          child: Text('Best match')),
                                      DropdownMenuItem(
                                          value: BookSort.title,
                                          child: Text('Title A–Z')),
                                      DropdownMenuItem(
                                          value: BookSort.author,
                                          child: Text('Author A–Z')),
                                      DropdownMenuItem(
                                          value: BookSort.newest,
                                          child: Text('Newest first')),
                                    ],
                                    onChanged: (value) =>
                                        setState(() => sort = value!),
                                  ),
                                  const SizedBox(width: 18),
                                  FilterChip(
                                    label: const Text('Group copies'),
                                    selected: c.dedupe,
                                    onSelected: c.setDedupe,
                                  ),
                                ]),
                              ),
                            ],
                            Expanded(
                                child: c.lastQuery.isEmpty
                                    ? _empty(
                                        'Your library search starts here',
                                        'Enter a title, author, or subject to explore all enabled libraries.',
                                        Icons.auto_stories_outlined)
                                    : groups.isEmpty && !c.searching
                                        ? _empty(
                                            'No books found yet',
                                            c.results.isEmpty
                                                ? 'Try another phrase or check which libraries are available.'
                                                : 'Try a different library or format filter.',
                                            Icons.search_off)
                                        : ListView.builder(
                                            padding: const EdgeInsets.fromLTRB(
                                                16, 8, 16, 20),
                                            itemCount: groups.length +
                                                (c.nextPages.isNotEmpty &&
                                                        !c.searching
                                                    ? 1
                                                    : 0),
                                            itemBuilder: (context, index) {
                                              if (index == groups.length)
                                                return Center(
                                                    child: Padding(
                                                  padding:
                                                      const EdgeInsets.all(20),
                                                  child: FilledButton.tonalIcon(
                                                    onPressed: c.loadingMore
                                                        ? null
                                                        : c.loadMore,
                                                    icon: const Icon(
                                                        Icons.expand_more),
                                                    label: Text(c.loadingMore
                                                        ? 'Loading more…'
                                                        : 'Load more books'),
                                                  ),
                                                ));
                                              final group = groups[index];
                                              final book = group.primary;
                                              return Card(
                                                margin: const EdgeInsets.only(
                                                    bottom: 10),
                                                clipBehavior: Clip.antiAlias,
                                                child: InkWell(
                                                  onTap: () => Navigator.push(
                                                      context,
                                                      MaterialPageRoute(
                                                        builder: (_) =>
                                                            BookDetail(
                                                                book: book,
                                                                copies: group
                                                                    .copies),
                                                      )),
                                                  child: Padding(
                                                    padding:
                                                        const EdgeInsets.all(
                                                            12),
                                                    child: Row(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          _Cover(book: book),
                                                          const SizedBox(
                                                              width: 16),
                                                          Expanded(
                                                              child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                              Text(book.title,
                                                                  maxLines: 2,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: Theme.of(
                                                                          context)
                                                                      .textTheme
                                                                      .titleMedium),
                                                              const SizedBox(
                                                                  height: 3),
                                                              Text(
                                                                  book.authors
                                                                          .isEmpty
                                                                      ? 'Author unknown'
                                                                      : book
                                                                          .authors
                                                                          .join(
                                                                              ', '),
                                                                  maxLines: 1,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis),
                                                              const SizedBox(
                                                                  height: 10),
                                                              Text(
                                                                  book
                                                                      .sourceName,
                                                                  maxLines: 1,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: Theme.of(
                                                                          context)
                                                                      .textTheme
                                                                      .bodySmall),
                                                              if (group
                                                                      .extraCopies >
                                                                  0)
                                                                Text(
                                                                    '+${group.extraCopies} more ${group.extraCopies == 1 ? 'copy' : 'copies'}',
                                                                    style: Theme.of(
                                                                            context)
                                                                        .textTheme
                                                                        .labelMedium),
                                                              const SizedBox(
                                                                  height: 6),
                                                              Wrap(
                                                                  spacing: 6,
                                                                  children: book
                                                                      .formats
                                                                      .take(4)
                                                                      .map((f) => Chip(
                                                                          visualDensity: VisualDensity
                                                                              .compact,
                                                                          label: Text(f
                                                                              .format
                                                                              .toUpperCase())))
                                                                      .toList()),
                                                            ],
                                                          )),
                                                          const Icon(Icons
                                                              .chevron_right),
                                                        ]),
                                                  ),
                                                ),
                                              );
                                            },
                                          )),
                          ]),
                        ),
                      ),
          );
        },
      );

  Widget _recovery(AppController c) => Center(
          child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 48),
          Padding(
              padding: const EdgeInsets.all(20),
              child: Text(c.initializationError!, textAlign: TextAlign.center)),
          FilledButton(
              onPressed: c.reset,
              child: const Text('Restore bundled libraries')),
        ],
      ));

  Widget _empty(String title, String detail, IconData icon) => Center(
          child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 56, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 16),
          Text(title,
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(detail, textAlign: TextAlign.center),
        ]),
      ));

  void _showFailures(BuildContext context, AppController c) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (context) => SafeArea(
            child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .6,
          child: Column(children: [
            const ListTile(
                title: Text('Library status'),
                subtitle:
                    Text('Results from available libraries are still shown.')),
            Expanded(
                child: ListView(children: [
              for (final source in c.sources.where((s) =>
                  c.statuses[s.id] != null &&
                  c.statuses[s.id] != SourceHealth.ok))
                ListTile(
                    title: Text(source.displayName),
                    subtitle: Text(c.searchErrors[source.id] ??
                        c.statuses[source.id]!.name)),
            ])),
          ]),
        )),
      );
}

class _Cover extends StatelessWidget {
  const _Cover({required this.book});
  final UnifiedBook book;
  @override
  Widget build(BuildContext context) => Container(
        width: 78,
        height: 112,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(6),
        ),
        clipBehavior: Clip.antiAlias,
        child: book.thumbnailUrl == null && book.coverUrl == null
            ? const Icon(Icons.menu_book_outlined, size: 36)
            : Image.network(book.thumbnailUrl ?? book.coverUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.menu_book_outlined, size: 36)),
      );
}
