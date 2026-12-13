import 'dart:convert';

import 'package:dapurkita/services/cooking_plans.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dapurkita/reminders');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  late bool permission;
  late String? stored;

  setUp(() {
    stored = null;
    calls = [];
    permission = true;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'load') return stored;
      if (call.method == 'write') stored = call.arguments as String;
      return call.method == 'allowed' ? permission : true;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'legacy plan names are translated without changing the saved reminder',
    () async {
      final date = DateTime.now().add(const Duration(days: 1));
      stored = jsonEncode([
        {
          'id': 'legacy',
          'name': 'Fried chicken',
          'when': date.millisecondsSinceEpoch,
          'remind': true,
        },
      ]);
      final original = stored;
      final store = CookingPlans(
        localizeNames: (names) async => {'Fried chicken': 'Ayam goreng'},
      );
      final plan = (await store.loadLocalized()).single;
      expect(plan.id, 'legacy');
      expect(plan.name, 'Ayam goreng');
      expect(plan.remind, isTrue);
      expect(stored, original);
    },
  );

  test(
    'plans persist in time order and editing replaces the same reminder',
    () async {
      final store = CookingPlans();
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      final first = await store.save(
        name: 'Pasta',
        when: tomorrow.add(const Duration(hours: 1)),
        remind: true,
        recipeId: '52771',
        imageUrl: 'https://example.com/pasta.jpg',
      );
      await store.save(name: 'Nasi', when: tomorrow, remind: false);
      expect((await CookingPlans().load()).map((plan) => plan.name), [
        'Nasi',
        'Pasta',
      ]);
      final updated = await store.save(
        id: first.id,
        name: first.name,
        when: tomorrow,
        remind: true,
      );
      expect(updated.id, first.id);
      expect(updated.recipeId, '52771');
      expect(updated.imageUrl, 'https://example.com/pasta.jpg');
      expect(
        (await store.load())
            .singleWhere((plan) => plan.id == first.id)
            .recipeId,
        '52771',
      );
      expect(
        calls
            .where((call) => call.method == 'schedule')
            .map((call) => call.arguments['id']),
        [first.id, first.id],
      );
      await store.remove(updated);
      expect(calls.any((call) => call.method == 'cancel'), isTrue);
      expect((await CookingPlans().load()).single.name, 'Nasi');
    },
  );

  test('denied permission preserves a plan with its reminder off', () async {
    permission = false;
    final store = CookingPlans();
    await store.save(
      name: 'Sup',
      when: DateTime.now().add(const Duration(hours: 1)),
      remind: true,
    );
    expect((await store.load()).single.remind, isFalse);
    expect(calls.any((call) => call.method == 'schedule'), isFalse);
  });
}
