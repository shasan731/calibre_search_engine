import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaml/yaml.dart';

import '../core/models.dart';

class SourceRepository {
  static const _key = 'sources_v1';
  Future<List<SourceConfig>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (saved != null)
      return (jsonDecode(saved) as List)
          .map((e) => SourceConfig.fromMap(e as Map))
          .toList();
    return reset();
  }

  Future<List<SourceConfig>> reset() async {
    final text = await rootBundle.loadString('assets/seed_sources.yaml');
    final yaml = loadYaml(text) as YamlMap;
    final list = yaml['sources'] as YamlList;
    final sources =
        list.map((e) => SourceConfig.fromMap(_plain(e) as Map)).toList();
    await save(sources);
    return sources;
  }

  Future<void> save(List<SourceConfig> sources) async {
    await (await SharedPreferences.getInstance()).setString(
      _key,
      jsonEncode(sources.map((e) => e.toJson()).toList()),
    );
  }

  Object? _plain(Object? value) {
    if (value is YamlMap) return value.map((k, v) => MapEntry('$k', _plain(v)));
    if (value is YamlList) return value.map(_plain).toList();
    return value;
  }
}
