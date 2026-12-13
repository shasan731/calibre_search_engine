import 'package:xml/xml.dart';

import '../core/errors.dart';
import '../core/models.dart';

class OpdsParser {
  SearchPage parse(
    String xml,
    SourceConfig source,
    PlatformKind platform,
    Uri responseUri,
  ) {
    try {
      final doc = XmlDocument.parse(xml);
      final books = doc.findAllElements('entry').map((entry) {
        String? text(String local) => entry.descendants
            .whereType<XmlElement>()
            .where((e) => e.name.local == local)
            .firstOrNull
            ?.innerText
            .trim();
        final links = entry.findElements('link').toList();
        final formats = <BookFormat>[];
        String? cover, thumb;
        for (final link in links) {
          final rel = link.getAttribute('rel') ?? '';
          final href = link.getAttribute('href');
          if (href == null) continue;
          final absolute = responseUri.resolve(href).toString();
          if (rel.contains('acquisition')) {
            final mime = link.getAttribute('type') ?? '';
            final title = link.getAttribute('title');
            final format = (title ?? mime.split('/').last.split('+').first)
                .toLowerCase();
            formats.add(
              BookFormat(
                format: format,
                url: absolute,
                sizeBytes: int.tryParse(link.getAttribute('length') ?? ''),
                mtime: link.getAttribute('mtime'),
              ),
            );
          } else if (rel.endsWith('/thumbnail')) {
            thumb = absolute;
          } else if (rel.endsWith('/image')) {
            cover = absolute;
          }
        }
        final authors = entry
            .findAllElements('author')
            .map(
              (a) => a.descendants
                  .whereType<XmlElement>()
                  .where((e) => e.name.local == 'name')
                  .firstOrNull
                  ?.innerText
                  .trim(),
            )
            .whereType<String>()
            .toList();
        final id = text('id') ?? text('title') ?? 'unknown';
        String? detail;
        if (platform == PlatformKind.calibreWeb) {
          final match = RegExp(r'/(?:cover|download)/(\d+)')
              .firstMatch(cover ?? formats.firstOrNull?.url ?? '');
          if (match != null)
            detail = responseUri.resolve('/book/${match.group(1)}').toString();
        }
        return UnifiedBook(
          sourceId: source.id,
          sourceName: source.displayName,
          platform: platform,
          id: id,
          title: text('title') ?? 'Untitled',
          authors: authors,
          language: text('language'),
          publishedDate: text('date') ?? text('published'),
          updatedDate: text('updated'),
          formats: formats,
          coverUrl: cover,
          thumbnailUrl: thumb,
          detailUrl: detail,
        );
      }).toList();
      String? next;
      for (final link in doc.rootElement.findElements('link')) {
        if (link.getAttribute('rel') == 'next') {
          final href = link.getAttribute('href');
          if (href != null) next = responseUri.resolve(href).toString();
        }
      }
      return SearchPage(books, nextUrl: next);
    } catch (e) {
      throw ParseFailure('Invalid OPDS feed: $e');
    }
  }

  String? searchTemplate(String xml, Uri base) {
    try {
      final doc = XmlDocument.parse(xml);
      for (final link in doc.findAllElements('link')) {
        if (link.getAttribute('rel') == 'search') {
          final href = link.getAttribute('href');
          if (href != null) return base.resolve(href).toString();
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }
}
