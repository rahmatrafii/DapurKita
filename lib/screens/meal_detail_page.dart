import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../models/meal.dart';
import '../services/cooking_plans.dart';
import '../services/favorite_recipes.dart';
import '../services/meal_service.dart';
import '../widgets/favorite_button.dart';
import '../widgets/meal_image.dart';
import '../widgets/recipe_attribution.dart';
import 'cooking_plans_page.dart';

class MealDetailPage extends StatefulWidget {
  const MealDetailPage({
    super.key,
    required this.meal,
    required this.service,
    required this.favorites,
    this.plans,
  });
  final Meal meal;
  final MealService service;
  final FavoriteRecipes favorites;
  final CookingPlans? plans;

  @override
  State<MealDetailPage> createState() => _MealDetailPageState();
}

class _MealDetailPageState extends State<MealDetailPage> {
  late Future<Meal> _detail;

  @override
  void initState() {
    super.initState();
    _detail = widget.service.detail(widget.meal.id);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text(
        'Detail resep',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: FutureBuilder<Meal>(
            future: _detail,
            builder: (context, snapshot) {
              final meal = snapshot.data ?? widget.meal;
              return ListView(
                key: const Key('detail-scroll'),
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: AspectRatio(
                      aspectRatio: 1.2,
                      child: MealImage(meal: meal),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          meal.name,
                          style: const TextStyle(
                            fontSize: 28,
                            height: 1.2,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      FavoriteButton(meal: meal, favorites: widget.favorites),
                    ],
                  ),
                  if (meal.category != 'Tanpa kategori' ||
                      meal.area != 'Resep internasional') ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (meal.category != 'Tanpa kategori')
                          Chip(
                            label: Text(meal.categoryLabel),
                            backgroundColor: green.withValues(alpha: 0.15),
                            side: BorderSide.none,
                          ),
                        if (meal.area != 'Resep internasional')
                          Chip(
                            label: Text(meal.area),
                            backgroundColor: pale,
                            side: BorderSide.none,
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 24),
                  if (widget.plans case final plans?) ...[
                    FilledButton.icon(
                      onPressed: () async {
                        final saved = await openCookingPlanForm(
                          context,
                          plans,
                          meal.name,
                          recipe: meal,
                        );
                        if (!context.mounted || saved == null) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              saved.remind
                                  ? 'Jadwal dan pengingat disimpan.'
                                  : 'Jadwal disimpan. Pengingat nonaktif.',
                            ),
                            action: SnackBarAction(
                              label: 'Lihat',
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => CookingPlansPage(
                                    store: plans,
                                    service: widget.service,
                                    favorites: widget.favorites,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.event_available_outlined),
                      label: const Text('Jadwalkan masak'),
                    ),
                    const SizedBox(height: 24),
                  ],
                  if (snapshot.connectionState != ConnectionState.done)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (snapshot.hasError)
                    Column(
                      children: [
                        Text(
                          snapshot.error is MealApiException
                              ? (snapshot.error as MealApiException).message
                              : 'Detail resep belum dapat dimuat.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () => setState(() {
                            _detail = widget.service.detail(widget.meal.id);
                          }),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Coba lagi'),
                        ),
                      ],
                    )
                  else ...[
                    const Text(
                      'Bahan & takaran',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (meal.ingredients.isEmpty)
                      const Text('Daftar bahan belum tersedia.')
                    else
                      for (final ingredient in meal.ingredients)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 3),
                                child: Icon(
                                  Icons.check_circle_outline,
                                  color: green,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  ingredient,
                                  style: const TextStyle(height: 1.6),
                                ),
                              ),
                            ],
                          ),
                        ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Divider(color: pale, thickness: 2),
                    ),
                    const Text(
                      'Cara memasak',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SelectableText(
                      meal.instructions,
                      style: const TextStyle(
                        color: ink,
                        height: 1.8,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 28),
                    RecipeAttribution(
                      translated: widget.service.translatesRecipes,
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
