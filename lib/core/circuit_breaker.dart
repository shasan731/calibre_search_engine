class CircuitBreaker {
  CircuitBreaker({
    this.threshold = 5,
    this.cooldown = const Duration(minutes: 5),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;
  final int threshold;
  final Duration cooldown;
  final DateTime Function() _clock;
  int failures = 0;
  DateTime? _openedAt;
  bool get allowsRequest =>
      _openedAt == null || _clock().difference(_openedAt!) >= cooldown;
  void success() {
    failures = 0;
    _openedAt = null;
  }

  void failure() {
    failures++;
    if (failures >= threshold) _openedAt = _clock();
  }
}
