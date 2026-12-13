import 'package:flutter/material.dart';

import '../app_colors.dart';

class RecipeAttribution extends StatelessWidget {
  const RecipeAttribution({super.key, required this.translated});

  final bool translated;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Text(
        'Sumber resep TheMealDB',
        style: TextStyle(color: muted, fontSize: 12),
      ),
      if (translated)
        TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Tentang terjemahan resep'),
              content: const Text(
                'Aplikasi ini memuat terjemahan otomatis dari Google. '
                'Google tidak memberikan jaminan tersurat maupun tersirat '
                'atas akurasi, keandalan, kelayakan jual, kesesuaian untuk '
                'tujuan tertentu, atau ketiadaan pelanggaran hak pihak lain.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Tutup'),
                ),
              ],
            ),
          ),
          child: Image.asset(
            'assets/images/google_translate_attribution.png',
            width: 125,
            semanticLabel: 'Terjemahan otomatis oleh Google',
          ),
        ),
    ],
  );
}
