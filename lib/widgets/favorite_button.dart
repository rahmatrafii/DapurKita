import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../models/meal.dart';
import '../services/favorite_recipes.dart';

class FavoriteButton extends StatelessWidget {
  const FavoriteButton({
    super.key,
    required this.meal,
    required this.favorites,
    this.onPhoto = false,
  });

  final Meal meal;
  final FavoriteRecipes favorites;
  final bool onPhoto;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: favorites,
    builder: (context, _) {
      final saved = favorites.contains(meal.id);
      final foreground = saved ? Theme.of(context).colorScheme.error : ink;
      return IconButton(
        tooltip: saved
            ? 'Hapus ${meal.name} dari Favorit'
            : 'Simpan ${meal.name} ke Favorit',
        isSelected: saved,
        icon: SizedBox.square(
          dimension: 34,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: onPhoto ? Colors.white : pale,
              border: onPhoto
                  ? Border.all(color: ink.withValues(alpha: 0.12))
                  : null,
            ),
            child: Center(
              child: Icon(
                saved ? Icons.favorite : Icons.favorite_border,
                size: 18,
                color: foreground,
              ),
            ),
          ),
        ),
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: EdgeInsets.zero,
          foregroundColor: foreground,
        ),
        onPressed: favorites.canEdit
            ? () async {
                final messenger = ScaffoldMessenger.of(context);
                try {
                  await favorites.toggle(meal);
                } on Exception {
                  if (messenger.mounted) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('Favorit gagal diperbarui. Coba lagi.'),
                      ),
                    );
                  }
                }
              }
            : null,
      );
    },
  );
}
