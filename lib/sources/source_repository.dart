import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaml/yaml.dart';

import '../core/models.dart';

class SourceRepository {
  static const _key = 'sources_v2';
  static const seedAsset = 'assets/seed_sources.yaml';

  Future<List<SourceConfig>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (saved != null) {
      try {
        final decoded = jsonDecode(saved);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map(SourceConfig.fromMap)
              .toList(growable: false);
        }
      } catch (_) {
        await prefs.remove(_key);
      }
    }
    return reset();
  }

  Future<List<SourceConfig>> reset() async {
    final text = await rootBundle.loadString(seedAsset);
    final sources = parseSeedYaml(text);
    if (sources.isEmpty) {
      throw const FormatException('The bundled source list is empty.');
    }
    await save(sources);
    return sources;
  }

  static List<SourceConfig> parseSeedYaml(String text) {
    final document = loadYaml(text);
    if (document is! YamlMap || document['sources'] is! YamlList) {
      throw const FormatException('Expected a YAML sources list.');
    }
    return (document['sources'] as YamlList)
        .map((entry) {
          if (entry is! YamlMap) {
            throw const FormatException('Every source must be a map.');
          }
          return SourceConfig.fromMap(
            Map<String, Object?>.fromEntries(
              entry.entries.map((item) => MapEntry('${item.key}', item.value)),
            ),
          );
        })
        .toList(growable: false);
  }

  Future<void> save(List<SourceConfig> sources) async {
    await (await SharedPreferences.getInstance()).setString(
      _key,
      jsonEncode(sources.map((e) => e.toJson()).toList()),
    );
  }
}
