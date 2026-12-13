import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/meal.dart';

class FavoriteRecipes extends ChangeNotifier {
  static const _channel = MethodChannel('dapurkita/favorites');
  List<Meal> _recipes = const [];
  bool _disposed = false;
  bool _loading = false;
  bool _loaded = false;
  bool _saving = false;

  bool get persistsOnDevice =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  List<Meal> get recipes => _recipes;
  bool get loading => !_loaded && _loading;
  bool get loadFailed => !_loaded && !_loading;
  bool get canEdit => _loaded && !_saving;

  bool contains(String id) => _recipes.any((recipe) => recipe.id == id);

  Future<void> load() async {
    if (_loading || _loaded) return;
    _loading = true;
    _notify();
    try {
      if (persistsOnDevice) {
        final raw = await _channel.invokeMethod<String>('load');
        _recipes = List.unmodifiable([
          for (final item in jsonDecode(raw ?? '[]') as List<dynamic>)
            Meal.fromJson(
              item as Map<String, dynamic>,
              categoryLabel: item['categoryLabel'] as String?,
            ),
        ]);
      }
      _loaded = true;
    } on Exception {
      _loaded = false;
    } on TypeError {
      _loaded = false;
    } finally {
      _loading = false;
      _notify();
    }
  }

  Future<void> toggle(Meal meal) async {
    if (!canEdit) return;
    final updated = contains(meal.id)
        ? _recipes.where((recipe) => recipe.id != meal.id).toList()
        : [meal, ..._recipes];
    _saving = true;
    _notify();
    try {
      if (persistsOnDevice) {
        await _channel.invokeMethod<void>(
          'write',
          jsonEncode([
            for (final recipe in updated)
              {
                'idMeal': recipe.id,
                'strMeal': recipe.name,
                'strCategory': recipe.category,
                'categoryLabel': recipe.categoryLabel,
                'strArea': recipe.area,
                'strMealThumb': recipe.imageUrl,
              },
          ]),
        );
      }
      _recipes = List.unmodifiable(updated);
    } finally {
      _saving = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
