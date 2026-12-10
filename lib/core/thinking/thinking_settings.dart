import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How much reasoning a model is asked to spend on an answer.
///
/// Every model thinks at [ThinkingLevel.high] unless the reader has chosen
/// something else, so a question is never quietly answered shallowly.
enum ThinkingLevel {
  off,
  low,
  medium,
  high;

  /// The value the server expects.
  String get wire => name;

  /// The value the reader sees.
  String get label => switch (this) {
        ThinkingLevel.off => 'Off',
        ThinkingLevel.low => 'Low',
        ThinkingLevel.medium => 'Medium',
        ThinkingLevel.high => 'High',
      };

  /// A one-line description of what the level asks for.
  String get summary => switch (this) {
        ThinkingLevel.off => 'Answer directly, without a reasoning pass',
        ThinkingLevel.low => 'Think briefly before answering',
        ThinkingLevel.medium => 'Work through the problem before answering',
        ThinkingLevel.high => 'Reason it through fully before answering',
      };
}

/// The reasoning effort held for each model.
///
/// The level belongs to the model, not to the app: every model carries its own
/// setting, and a model that has never been touched thinks at high.
class ThinkingSettings extends ChangeNotifier {
  ThinkingSettings._();

  /// The one set of levels the app shares.
  static final ThinkingSettings instance = ThinkingSettings._();

  static const _key = 'collider_thinking_v1';

  final Map<String, ThinkingLevel> _levels = {};
  bool _loaded = false;

  /// The level a model uses. Unset means high - the default for every model.
  ThinkingLevel levelFor(String modelId) => _levels[modelId] ?? ThinkingLevel.high;

  /// The level shared by the models in play. When they differ, the first
  /// model's level is shown, so the reader can still see where they stand.
  ThinkingLevel sharedLevel(Iterable<String> modelIds) {
    ThinkingLevel shared = ThinkingLevel.high;
    var first = true;
    for (final id in modelIds) {
      final level = levelFor(id);
      if (first) {
        shared = level;
        first = false;
      } else if (level != shared) {
        return shared;
      }
    }
    return shared;
  }

  /// The levels for a set of models, in the shape the server expects.
  Map<String, String> payloadFor(Iterable<String> modelIds) => {
        for (final id in modelIds) id: levelFor(id).wire,
      };

  /// Sets one model's level.
  void setLevel(String modelId, ThinkingLevel level) {
    if (level == ThinkingLevel.high) {
      // High is the default, so it is never written down.
      _levels.remove(modelId);
    } else {
      _levels[modelId] = level;
    }
    notifyListeners();
    _persist();
  }

  /// Sets the level for every model in play.
  void setLevelForAll(Iterable<String> modelIds, ThinkingLevel level) {
    for (final id in modelIds) {
      if (level == ThinkingLevel.high) {
        _levels.remove(id);
      } else {
        _levels[id] = level;
      }
    }
    notifyListeners();
    _persist();
  }

  /// Reads the saved levels. A read failure leaves every model at high.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_key);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      for (final entry in decoded.entries) {
        final level = ThinkingLevel.values.where((l) => l.wire == '${entry.value}').firstOrNull;
        if (level != null) _levels['${entry.key}'] = level;
      }
      notifyListeners();
    } catch (_) {
      // Every model keeps its default of high.
      _levels.clear();
    }
  }

  Future<void> _persist() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, jsonEncode({for (final e in _levels.entries) e.key: e.value.wire}));
    } catch (_) {
      // The levels still hold for this session.
    }
  }
}
