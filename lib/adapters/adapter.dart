import '../core/models.dart';

abstract interface class Adapter {
  String get id;
  Future<SearchPage> search(String query, {String? pageUrl});
  Future<UnifiedBook?> getBook(String id) async => null;
  Future<SourceHealth> healthCheck();
}
