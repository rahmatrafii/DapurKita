import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../services/cooking_plans.dart';
import '../services/favorite_recipes.dart';
import '../services/meal_service.dart';
import '../widgets/favorite_button.dart';
import '../widgets/meal_image.dart';
import 'meal_detail_page.dart';

class FavoritesPage extends StatelessWidget {
  const FavoritesPage({
    super.key,
    required this.favorites,
    required this.service,
    required this.plans,
  });

  final FavoriteRecipes favorites;
  final MealService service;
  final CookingPlans plans;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: pale,
    appBar: AppBar(
      backgroundColor: pale,
      title: const Text(
        'Favorit',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListenableBuilder(
            listenable: favorites,
            builder: (context, _) {
              if (favorites.loading) {
                return const Center(child: CircularProgressIndicator());
              }
              if (favorites.loadFailed) {
                return Center(
                  child: OutlinedButton(
                    onPressed: favorites.load,
                    child: const Text('Favorit gagal dimuat. Coba lagi'),
                  ),
                );
              }
              if (favorites.recipes.isEmpty) {
                return ListView(
                  padding: const EdgeInsets.fromLTRB(24, 72, 24, 32),
                  children: [
                    const Icon(Icons.favorite_border, size: 42, color: ink),
                    const SizedBox(height: 16),
                    Text(
                      'Belum ada resep favorit',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Ketuk ikon hati pada resep untuk menyimpannya di sini.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    Center(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Jelajahi resep'),
                      ),
                    ),
                  ],
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                itemCount: favorites.recipes.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final meal = favorites.recipes[index];
                  return Card(
                    margin: EdgeInsets.zero,
                    color: Colors.white,
                    elevation: 0,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(color: ink.withValues(alpha: 0.12)),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: MealImage(meal: meal, width: 56, height: 56),
                      ),
                      title: Text(
                        meal.name,
                        style: const TextStyle(
                          color: onGreen,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        meal.categoryLabel,
                        style: const TextStyle(color: muted),
                      ),
                      trailing: FavoriteButton(
                        meal: meal,
                        favorites: favorites,
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => MealDetailPage(
                            meal: meal,
                            service: service,
                            plans: plans,
                            favorites: favorites,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    ),
  );
}
