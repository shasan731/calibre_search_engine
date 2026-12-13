import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'adapters/fingerprinter.dart';
import 'adapters/registry.dart';
import 'core/http_service.dart';
import 'core/models.dart';
import 'core/search_coordinator.dart';
import 'sources/source_repository.dart';

class AppController extends ChangeNotifier {
  AppController({HttpService? http, SourceRepository? repository})
      : http = http ?? NativeHttpService(),
        repository = repository ?? SourceRepository();
  final HttpService http;
  final SourceRepository repository;
  List<SourceConfig> sources = [];
  List<UnifiedBook> results = [];
  final Map<String, SourceHealth> statuses = {};
  bool loading = true, searching = false, dedupe = true;
  Future<void> initialize() async {
    sources = await repository.load();
    loading = false;
    notifyListeners();
  }

  Future<void> search(String query) async {
    if (query.trim().isEmpty) return;
    results = [];
    statuses.clear();
    searching = true;
    notifyListeners();
    await for (final batch in SearchCoordinator(
      AdapterRegistry(http),
    ).search(query.trim(), sources)) {
      statuses[batch.source.id] = batch.health;
      if (dedupe) {
        final keys = results.map((b) => b.dedupeKey).toSet();
        results.addAll(batch.books.where((b) => !keys.contains(b.dedupeKey)));
      } else {
        results.addAll(batch.books);
      }
      notifyListeners();
    }
    searching = false;
    notifyListeners();
  }

  Future<Fingerprint> detect(String url) => Fingerprinter(http)
      .inspect(SourceConfig(id: 'probe', url: _normalized(url)));
  Future<void> add(String url, Fingerprint fp) async {
    final normalized = _normalized(url);
    final id = Uri.parse(normalized)
        .authority
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_');
    sources = [
      ...sources,
      SourceConfig(id: id, url: normalized, platformHint: _wire(fp.platform)),
    ];
    await repository.save(sources);
    notifyListeners();
  }

  Future<void> toggle(SourceConfig source, bool value) async {
    sources = sources
        .map((s) => s.id == source.id ? s.copyWith(enabled: value) : s)
        .toList();
    await repository.save(sources);
    notifyListeners();
  }

  Future<void> remove(SourceConfig source) async {
    sources = sources.where((s) => s.id != source.id).toList();
    await repository.save(sources);
    notifyListeners();
  }

  Future<void> credentials(
    SourceConfig source,
    String username,
    String password,
    String authKind,
  ) async {
    const storage = FlutterSecureStorage();
    await storage.write(key: 'source_password_${source.id}', value: password);
    sources = sources
        .map(
          (s) => s.id == source.id
              ? s.copyWith(username: username, authKind: authKind)
              : s,
        )
        .toList();
    await repository.save(sources);
    notifyListeners();
  }

  Future<void> reset() async {
    sources = await repository.reset();
    notifyListeners();
  }

  void setDedupe(bool v) {
    dedupe = v;
    notifyListeners();
  }

  String _normalized(String value) {
    var v = value.trim();
    if (!v.contains('://')) v = 'http://$v';
    return v.endsWith('/') ? v : '$v/';
  }

  String _wire(PlatformKind p) => switch (p) {
        PlatformKind.calibreCs => 'calibre-cs',
        PlatformKind.calibreWeb => 'calibre-web',
        PlatformKind.customJson => 'custom-json',
        PlatformKind.opdsGeneric => 'opds-generic',
        PlatformKind.unknown => 'unknown',
      };
}
