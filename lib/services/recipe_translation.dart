import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

typedef RecipeTranslation = Future<List<String>> Function(
  List<String> texts, {
  required bool toEnglish,
});

RecipeTranslation? get androidRecipeTranslation =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android
    ? _translateOnAndroid
    : null;

Future<List<String>> _translateOnAndroid(
  List<String> texts, {
  required bool toEnglish,
}) async {
  const channel = MethodChannel('dapurkita/recipe_translation');
  return await channel.invokeListMethod<String>('translate', {
        'texts': texts,
        'toEnglish': toEnglish,
      }) ??
      const [];
}

const categoryLabels = {
  'Beef': 'Daging sapi',
  'Breakfast': 'Sarapan',
  'Chicken': 'Ayam',
  'Dessert': 'Hidangan penutup',
  'Goat': 'Daging kambing',
  'Lamb': 'Daging domba',
  'Miscellaneous': 'Aneka hidangan',
  'Pasta': 'Pasta',
  'Pork': 'Daging babi',
  'Seafood': 'Hidangan laut',
  'Side': 'Hidangan pendamping',
  'Starter': 'Hidangan pembuka',
  'Vegan': 'Vegan',
  'Vegetarian': 'Vegetarian',
};

const countryLabels = {
  'United States': 'Amerika Serikat',
  'United Kingdom': 'Britania Raya',
  'Saudi Arabia': 'Arab Saudi',
  'Turkey': 'Turki',
  'Turkish': 'Turki',
  'Unknown': 'Asal tidak diketahui',
};

const measurementUnits = {
  'tsp': 'sdt',
  'tsps': 'sdt',
  'teaspoon': 'sdt',
  'teaspoons': 'sdt',
  'tbsp': 'sdm',
  'tbs': 'sdm',
  'tablespoon': 'sdm',
  'tablespoons': 'sdm',
  'cup': 'cangkir',
  'cups': 'cangkir',
  'pinch': 'sejumput',
  'pinches': 'jumput',
  'clove': 'siung',
  'cloves': 'siung',
  'g': 'g',
  'kg': 'kg',
  'ml': 'ml',
  'l': 'l',
  'oz': 'oz',
  'lb': 'lb',
  'lbs': 'lb',
};

final _quantityPrefix = RegExp(r'^[0-9\s.,+½¼¾⅓⅔⅛⅜⅝⅞/–-]+');

(String, String) splitMeasure(String measure) {
  final number = _quantityPrefix.stringMatch(measure) ?? '';
  return (number.trimRight(), measure.substring(number.length).trim());
}

final _instructionBreak = RegExp(r'[\r\n]+');
final _sentenceBreak = RegExp(r'(?<=[.!?])\s+(?=[A-Z])');

List<String> instructionParagraphs(String instructions) => instructions
    .split(_instructionBreak)
    .map((paragraph) => paragraph.trim())
    .where((paragraph) => paragraph.isNotEmpty)
    .toList();

List<String> instructionSentences(String paragraph) =>
    paragraph.split(_sentenceBreak);
