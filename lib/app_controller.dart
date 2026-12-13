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
  final Map<String, String> nextPages = {};
  final Map<String, String> searchErrors = {};
  final Map<String, SourceHealth> statuses = {};
  bool loading = true, searching = false, dedupe = true;
  bool loadingMore = false;
  String lastQuery = '';
  int _searchVersion = 0;
  SearchCoordinator? _coordinator;
  String? initializationError;
  Future<void> initialize() async {
    loading = true;
    initializationError = null;
    notifyListeners();
    try {
      sources = await repository.load();
    } catch (error) {
      initializationError = 'Could not load the bundled libraries: $error';
      sources = [];
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> search(String query) async {
    if (query.trim().isEmpty) return;
    final version = ++_searchVersion;
    lastQuery = query.trim();
    results = [];
    nextPages.clear();
    searchErrors.clear();
    statuses.clear();
    searching = true;
    notifyListeners();
    _coordinator = SearchCoordinator(AdapterRegistry(http));
    await for (final batch in _coordinator!.search(lastQuery, sources)) {
      if (version != _searchVersion) return;
      statuses[batch.source.id] = batch.health;
      if (batch.error != null) searchErrors[batch.source.id] = batch.error!;
      if (batch.nextUrl != null) nextPages[batch.source.id] = batch.nextUrl!;
      results.addAll(batch.books);
      notifyListeners();
    }
    if (version != _searchVersion) return;
    searching = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (loadingMore || searching || nextPages.isEmpty) return;
    final version = _searchVersion;
    final pending = Map<String, String>.from(nextPages);
    nextPages.clear();
    loadingMore = true;
    notifyListeners();
    final registry = AdapterRegistry(http);
    for (final entry in pending.entries) {
      if (version != _searchVersion) return;
      final source = sources.where((s) => s.id == entry.key).firstOrNull;
      if (source == null || !source.enabled) continue;
      try {
        final adapter = await registry.forSource(source);
        final page = await adapter?.search(lastQuery, pageUrl: entry.value);
        if (version != _searchVersion) return;
        if (page != null) {
          results.addAll(page.books);
          if (page.nextUrl != null) nextPages[source.id] = page.nextUrl!;
          statuses[source.id] = SourceHealth.ok;
        }
      } catch (error) {
        if (version != _searchVersion) return;
        statuses[source.id] = SourceHealth.degraded;
        searchErrors[source.id] = '$error';
        nextPages[source.id] = entry.value;
      }
      notifyListeners();
    }
    if (version != _searchVersion) return;
    loadingMore = false;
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

  Future<SourceHealth> checkSource(SourceConfig source) async {
    statuses[source.id] = SourceHealth.checking;
    notifyListeners();
    try {
      final adapter = await AdapterRegistry(http).forSource(source);
      final health = adapter == null
          ? SourceHealth.unsupported
          : await adapter.healthCheck();
      statuses[source.id] = health;
      return health;
    } catch (_) {
      statuses[source.id] = SourceHealth.down;
      return SourceHealth.down;
    } finally {
      notifyListeners();
    }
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
    loading = true;
    initializationError = null;
    notifyListeners();
    try {
      sources = await repository.reset();
    } catch (error) {
      initializationError = 'Could not restore bundled libraries: $error';
    } finally {
      loading = false;
      notifyListeners();
    }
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
