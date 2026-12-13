import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/meal.dart';
import 'recipe_translation.dart';

class MealApiException implements Exception {
  const MealApiException(this.message);
  final String message;
}

class MealService {
  MealService({http.Client? client, this._translate})
    : _client = client ?? http.Client();

  final http.Client _client;
  final RecipeTranslation? _translate;
  final _indonesian = <String, String>{};
  final _english = <String, String>{};

  bool get translatesRecipes => _translate != null;

  Future<Map<String, dynamic>> _get(
    String endpoint,
    Map<String, String> query,
  ) async {
    final uri = Uri.https(
      'www.themealdb.com',
      '/api/json/v1/1/$endpoint',
      query,
    );
    try {
      final response = await _client
          .get(uri)
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw MealApiException(
          'Server bermasalah (HTTP ${response.statusCode}). Coba lagi.',
        );
      }
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is! Map<String, dynamic>) throw const FormatException();
      return body;
    } on TimeoutException {
      throw const MealApiException(
        'Server terlalu lama merespons. Silakan coba lagi.',
      );
    } on http.ClientException {
      throw const MealApiException(
        'Tidak dapat terhubung. Periksa koneksi internet Anda.',
      );
    } on FormatException {
      throw const MealApiException('Data dari server tidak dapat diproses.');
    }
  }

  List<Map<String, dynamic>> _items(
    Map<String, dynamic> body,
    String key, {
    bool allowNull = false,
  }) {
    final items = body[key];
    if (allowNull && body.containsKey(key) && items == null) return [];
    if (items is! List || items.any((item) => item is! Map<String, dynamic>)) {
      throw const MealApiException('Data dari server tidak dapat diproses.');
    }
    return items.cast<Map<String, dynamic>>();
  }

  Future<void> _translateTexts(
    Iterable<String> texts, {
    bool toEnglish = false,
  }) async {
    final translate = _translate;
    if (translate == null) return;
    final cache = toEnglish ? _english : _indonesian;
    final missing = texts
        .toSet()
        .where((text) => !cache.containsKey(text))
        .toList();
    if (missing.isEmpty) return;
    try {
      final translated = await translate(
        missing,
        toEnglish: toEnglish,
      ).timeout(const Duration(seconds: 90));
      if (translated.length != missing.length ||
          translated.any((text) => text.trim().isEmpty)) {
        throw const FormatException();
      }
      if (cache.length + missing.length > 4096) cache.clear();
      for (var i = 0; i < missing.length; i++) {
        cache[missing[i]] = translated[i].trim();
      }
    } on Exception {
      throw const MealApiException(
        'Terjemahan belum tersedia. Sambungkan perangkat ke internet, lalu coba lagi.',
      );
    }
  }

  String _label(String category) =>
      categoryLabels[category] ?? _indonesian[category] ?? category;

  Future<Map<String, String>> localizeNames(Iterable<String> names) async {
    await _translateTexts(names);
    return {for (final name in names) name: _indonesian[name] ?? name};
  }

  String? _text(Map<String, dynamic> item, String key) {
    final value = item[key];
    return value is String && value.trim().isNotEmpty ? value.trim() : null;
  }

  String? _country(Map<String, dynamic> item) =>
      _text(item, 'strCountry') ?? _text(item, 'strArea');

  Iterable<String> _recipeTexts(
    Map<String, dynamic> item, {
    required bool detail,
    String? category,
  }) sync* {
    if (_text(item, 'strMeal') case final name?) yield name;
    if (_country(item) case final country?
        when !countryLabels.containsKey(country)) {
      yield country;
    }
    final code = category ?? _text(item, 'strCategory');
    if (code != null && !categoryLabels.containsKey(code)) yield code;
    if (!detail) return;
    if (_text(item, 'strInstructions') case final instructions?) {
      for (final paragraph in instructionParagraphs(instructions)) {
        yield* instructionSentences(paragraph);
      }
    }
    for (var i = 1; i <= 20; i++) {
      if (_text(item, 'strIngredient$i') case final ingredient?) {
        yield ingredient;
        if (_text(item, 'strMeasure$i') case final measure?) {
          final (_, unit) = splitMeasure(measure);
          if (unit.isNotEmpty &&
              !measurementUnits.containsKey(unit.toLowerCase())) {
            yield unit;
          }
        }
      }
    }
  }

  String _indonesianMeasure(String measure) {
    final (quantity, unit) = splitMeasure(measure);
    final name =
        measurementUnits[unit.toLowerCase()] ?? _indonesian[unit] ?? unit;
    return '$quantity $name'.trim();
  }

  Future<List<Meal>> _meals(
    Map<String, dynamic> body, {
    String? category,
    bool detail = false,
  }) async {
    try {
      final items = _items(body, 'meals', allowNull: true);
      await _translateTexts(
        items.expand(
          (item) => _recipeTexts(item, detail: detail, category: category),
        ),
      );
      return [
        for (final item in items)
          Meal.fromJson(
            {
              ...item,
              if (_text(item, 'strMeal') case final name?)
                'strMeal': _indonesian[name] ?? name,
              'strCategory': ?category,
              if (translatesRecipes && _country(item) != null)
                'strArea':
                    countryLabels[_country(item)] ??
                    _indonesian[_country(item)],
              if (translatesRecipes && detail) ...{
                if (_text(item, 'strInstructions') case final instructions?)
                  'strInstructions': instructionParagraphs(instructions)
                      .map(
                        (paragraph) => instructionSentences(paragraph)
                            .map(
                              (sentence) => _indonesian[sentence] ?? sentence,
                            )
                            .join(' '),
                      )
                      .join('\n\n'),
                for (var i = 1; i <= 20; i++) ...{
                  if (_text(item, 'strIngredient$i') case final ingredient?)
                    'strIngredient$i': _indonesian[ingredient] ?? ingredient,
                  if (_text(item, 'strMeasure$i') case final measure?)
                    'strMeasure$i': _indonesianMeasure(measure),
                },
              },
            },
            categoryLabel: _label(
              category ?? _text(item, 'strCategory') ?? 'Tanpa kategori',
            ),
          ),
      ];
    } on FormatException {
      throw const MealApiException(
        'Data resep dari server tidak dapat diproses.',
      );
    }
  }

  Future<List<Map<String, dynamic>>> _searchItems(String keyword) async {
    if (keyword.isNotEmpty) {
      await _translateTexts([keyword], toEnglish: true);
    }
    final english = _english[keyword];
    if (english == null || english.toLowerCase() == keyword.toLowerCase()) {
      return _items(
        await _get('search.php', {'s': keyword}),
        'meals',
        allowNull: true,
      );
    }
    final results = await Future.wait([
      _get('search.php', {'s': keyword}),
      _get('search.php', {'s': english}),
    ]);
    final unique = <Object?, Map<String, dynamic>>{
      for (final result in results)
        for (final item in _items(result, 'meals', allowNull: true))
          item['idMeal']: item,
    };
    return unique.values.toList();
  }

  Future<List<Meal>> search(String query) async =>
      _meals({'meals': await _searchItems(query.trim())});

  Future<Meal?> findByTitle(String title) async {
    final keyword = title.trim();
    if (keyword.isEmpty) return null;
    final items = await _searchItems(keyword);
    final rawMatches = items
        .where(
          (item) =>
              _text(item, 'strMeal')?.toLowerCase() == keyword.toLowerCase(),
        )
        .take(2)
        .toList();
    if (rawMatches.length == 1) {
      return (await _meals({'meals': rawMatches})).single;
    }
    if (rawMatches.length > 1) return null;
    final matches = await _meals({'meals': items});
    return matches
        .where((meal) => meal.name.toLowerCase() == keyword.toLowerCase())
        .singleOrNull;
  }

  Future<Map<String, String>> categories() async {
    final items = _items(await _get('categories.php', {}), 'categories');
    final codes = items.map((item) {
      final name = item['strCategory'];
      if (name is! String || name.trim().isEmpty) {
        throw const MealApiException(
          'Kategori dari server tidak dapat diproses.',
        );
      }
      return name.trim();
    }).toSet();
    await _translateTexts(
      codes.where((code) => !categoryLabels.containsKey(code)),
    );
    return {for (final code in codes) code: _label(code)};
  }

  Future<List<Meal>> byCategory(String category) async =>
      _meals(await _get('filter.php', {'c': category}), category: category);

  Future<Meal> detail(String id) async {
    final meals = await _meals(
      await _get('lookup.php', {'i': id}),
      detail: true,
    );
    if (meals.isEmpty) {
      throw const MealApiException('Resep ini sudah tidak tersedia.');
    }
    return meals.first;
  }

  void close() => _client.close();
}
