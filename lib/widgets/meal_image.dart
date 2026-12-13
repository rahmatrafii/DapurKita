import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../models/meal.dart';

class MealImage extends StatelessWidget {
  MealImage({super.key, required Meal meal, this.width, this.height})
    : imageUrl = meal.imageUrl,
      name = meal.name;

  const MealImage.fromUrl({
    super.key,
    required this.imageUrl,
    required this.name,
    this.width,
    this.height,
  });

  final String imageUrl;
  final String name;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final placeholder = SizedBox(
      width: width,
      height: height,
      child: const ColoredBox(
        color: pale,
        child: Center(
          child: Icon(Icons.restaurant_outlined, color: ink, size: 36),
        ),
      ),
    );
    if (imageUrl.isEmpty) return placeholder;
    return Image.network(
      imageUrl,
      width: width,
      height: height,
      fit: BoxFit.cover,
      semanticLabel: 'Foto $name',
      frameBuilder: (_, child, frame, synchronous) =>
          frame != null || synchronous ? child : placeholder,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}
