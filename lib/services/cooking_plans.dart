import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class CookingPlan {
  const CookingPlan(
    this.id,
    this.name,
    this.when,
    this.remind, {
    this.nameInIndonesian = true,
    this.recipeId,
    this.imageUrl,
  });

  factory CookingPlan.fromJson(Map<String, dynamic> json) => CookingPlan(
    json['id'] as String,
    json['name'] as String,
    DateTime.fromMillisecondsSinceEpoch(json['when'] as int),
    json['remind'] as bool,
    nameInIndonesian: json['nameInIndonesian'] == true,
    recipeId: json['recipeId'] as String?,
    imageUrl: json['imageUrl'] as String?,
  );

  final String id;
  final String name;
  final DateTime when;
  final bool remind;
  final bool nameInIndonesian;
  final String? recipeId;
  final String? imageUrl;

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'when': when.millisecondsSinceEpoch,
    'remind': remind,
    'nameInIndonesian': nameInIndonesian,
    'recipeId': ?recipeId,
    'imageUrl': ?imageUrl,
  };
}

class CookingPlans {
  CookingPlans({this.localizeNames});

  final Future<Map<String, String>> Function(Iterable<String>)? localizeNames;
  static const _channel = MethodChannel('dapurkita/reminders');
  List<CookingPlan> _session = [];

  bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<List<CookingPlan>> load() async {
    final raw = android ? await _channel.invokeMethod<String>('load') : null;
    final plans = android
        ? (jsonDecode(raw ?? '[]') as List)
              .map((item) => CookingPlan.fromJson(item as Map<String, dynamic>))
              .toList()
        : [..._session];
    return plans..sort((a, b) => a.when.compareTo(b.when));
  }

  Future<List<CookingPlan>> loadLocalized() async {
    final plans = await load();
    final translate = localizeNames;
    final names = plans
        .where((plan) => !plan.nameInIndonesian)
        .map((plan) => plan.name)
        .toSet();
    if (translate == null || names.isEmpty) return plans;

    final Map<String, String> translations;
    try {
      translations = await translate(names);
    } on Exception {
      return plans;
    }

    // Read again after translation to respect changes made while it loaded.
    final current = await load();
    return [
      for (final plan in current)
        if (!plan.nameInIndonesian && translations[plan.name] != null)
          CookingPlan(
            plan.id,
            translations[plan.name]!,
            plan.when,
            plan.remind,
            recipeId: plan.recipeId,
            imageUrl: plan.imageUrl,
          )
        else
          plan,
    ];
  }

  Future<bool> remindersAllowed() async =>
      android && (await _channel.invokeMethod<bool>('enabled') ?? false);

  Future<void> _write(List<CookingPlan> plans) async {
    if (android) {
      await _channel.invokeMethod<void>('write', jsonEncode(plans));
    } else {
      _session = plans;
    }
  }

  Future<CookingPlan> save({
    String? id,
    required String name,
    required DateTime when,
    required bool remind,
    bool nameInIndonesian = true,
    String? recipeId,
    String? imageUrl,
  }) async {
    if (!when.isAfter(DateTime.now())) {
      throw ArgumentError('Pilih tanggal dan jam yang akan datang.');
    }
    final plans = await load();
    var enabled =
        remind &&
        android &&
        (await _channel.invokeMethod<bool>('allowed') ?? false);
    final planId = id ?? DateTime.now().microsecondsSinceEpoch.toString();
    final previous = plans.where((plan) => plan.id == planId).firstOrNull;
    plans.removeWhere((plan) => plan.id == planId);
    var plan = CookingPlan(
      planId,
      name,
      when,
      enabled,
      nameInIndonesian: nameInIndonesian,
      recipeId: recipeId ?? previous?.recipeId,
      imageUrl: imageUrl ?? previous?.imageUrl,
    );
    await _write([...plans, plan]);

    if (enabled) {
      try {
        enabled =
            await _channel.invokeMethod<bool>('schedule', plan.toJson()) ??
            false;
      } on PlatformException {
        enabled = false;
      }
      if (!enabled) {
        plan = CookingPlan(
          planId,
          name,
          when,
          false,
          nameInIndonesian: nameInIndonesian,
          recipeId: plan.recipeId,
          imageUrl: plan.imageUrl,
        );
        await _write([...plans, plan]);
      }
    } else if (android && id != null) {
      await _channel.invokeMethod<void>('cancel', id);
    }
    return plan;
  }

  Future<void> remove(CookingPlan plan) async {
    final plans = await load();
    plans.removeWhere((item) => item.id == plan.id);
    await _write(plans);
    if (android) await _channel.invokeMethod<void>('cancel', plan.id);
  }
}
