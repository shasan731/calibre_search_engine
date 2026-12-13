import 'package:flutter_test/flutter_test.dart';
import 'package:calibre_search_engine/core/circuit_breaker.dart';

void main() {
  test('opens at threshold and permits half-open after cooldown', () {
    var now = DateTime(2025);
    final b = CircuitBreaker(
      threshold: 2,
      cooldown: const Duration(minutes: 5),
      clock: () => now,
    );
    b.failure();
    expect(b.allowsRequest, true);
    b.failure();
    expect(b.allowsRequest, false);
    now = now.add(const Duration(minutes: 5));
    expect(b.allowsRequest, true);
    b.success();
    expect(b.failures, 0);
  });
}
