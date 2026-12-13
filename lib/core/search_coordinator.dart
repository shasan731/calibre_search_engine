import 'dart:async';

import '../adapters/registry.dart';
import 'circuit_breaker.dart';
import 'models.dart';

class SourceBatch {
  const SourceBatch(this.source, this.books, this.health,
      {this.error, this.nextUrl});
  final SourceConfig source;
  final List<UnifiedBook> books;
  final SourceHealth health;
  final String? error;
  final String? nextUrl;
}

class SearchCoordinator {
  SearchCoordinator(this.registry, {this.globalConcurrency = 12});
  final AdapterRegistry registry;
  final int globalConcurrency;
  final Map<String, CircuitBreaker> _breakers = {};
  Stream<SourceBatch> search(String query, List<SourceConfig> sources) {
    final controller = StreamController<SourceBatch>();
    final queue = sources.where((s) => s.enabled).toList();
    var cursor = 0, active = 0;
    void launch() {
      while (active < globalConcurrency && cursor < queue.length) {
        final source = queue[cursor++],
            breaker = _breakers.putIfAbsent(source.id, CircuitBreaker.new);
        if (!breaker.allowsRequest) {
          controller.add(
            SourceBatch(
              source,
              const [],
              SourceHealth.down,
              error: 'Circuit open',
            ),
          );
          continue;
        }
        active++;
        () async {
          try {
            final adapter = await registry.forSource(source);
            if (adapter == null) {
              controller.add(
                SourceBatch(source, const [], SourceHealth.unsupported),
              );
            } else {
              final page = await adapter.search(query);
              breaker.success();
              controller.add(SourceBatch(source, page.books, SourceHealth.ok,
                  nextUrl: page.nextUrl));
            }
          } catch (e) {
            breaker.failure();
            controller.add(
              SourceBatch(source, const [], SourceHealth.down, error: '$e'),
            );
          } finally {
            active--;
            if (cursor >= queue.length && active == 0) {
              await controller.close();
            } else {
              launch();
            }
          }
        }();
      }
      if (queue.isEmpty) controller.close();
    }

    launch();
    return controller.stream;
  }
}
