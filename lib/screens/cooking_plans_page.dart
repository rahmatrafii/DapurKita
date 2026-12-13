import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../models/meal.dart';
import '../services/cooking_plans.dart';
import '../services/favorite_recipes.dart';
import '../services/meal_service.dart';
import '../widgets/meal_image.dart';
import 'meal_detail_page.dart';

String _date(DateTime date) {
  const months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

String _time(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}.${time.minute.toString().padLeft(2, '0')}';

Future<CookingPlan?> openCookingPlanForm(
  BuildContext context,
  CookingPlans store,
  String name, {
  CookingPlan? plan,
  Meal? recipe,
}) => showDialog<CookingPlan>(
  context: context,
  barrierDismissible: false,
  builder: (_) =>
      _PlanForm(store: store, name: name, plan: plan, recipe: recipe),
);

class _PlanForm extends StatefulWidget {
  const _PlanForm({
    required this.store,
    required this.name,
    this.plan,
    this.recipe,
  });
  final CookingPlans store;
  final String name;
  final CookingPlan? plan;
  final Meal? recipe;

  @override
  State<_PlanForm> createState() => _PlanFormState();
}

class _PlanFormState extends State<_PlanForm> {
  late DateTime _dateValue;
  late TimeOfDay _timeValue;
  late bool _remind;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final initial = widget.plan?.when ?? now.add(const Duration(hours: 1));
    _dateValue = initial.isAfter(now)
        ? initial
        : now.add(const Duration(hours: 1));
    _timeValue = TimeOfDay.fromDateTime(_dateValue);
    _remind = widget.plan?.remind ?? false;
  }

  Future<void> _save() async {
    final when = DateTime(
      _dateValue.year,
      _dateValue.month,
      _dateValue.day,
      _timeValue.hour,
      _timeValue.minute,
    );
    if (!when.isAfter(DateTime.now())) {
      setState(() => _error = 'Pilih tanggal dan jam yang akan datang.');
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      final plan = await widget.store.save(
        id: widget.plan?.id,
        name: widget.name,
        when: when,
        remind: _remind,
        nameInIndonesian: widget.plan?.nameInIndonesian ?? true,
        recipeId: widget.recipe?.id,
        imageUrl: widget.recipe?.imageUrl,
      );
      if (!mounted) return;
      Navigator.pop(context, plan);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Jadwal gagal disimpan. Coba lagi.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(widget.plan == null ? 'Jadwalkan masak' : 'Ubah jadwal'),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.name, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(_date(_dateValue)),
            onPressed: _saving
                ? null
                : () async {
                    final now = DateUtils.dateOnly(DateTime.now());
                    final selected = await showDatePicker(
                      context: context,
                      initialDate: _dateValue.isBefore(now) ? now : _dateValue,
                      firstDate: now,
                      lastDate: DateTime(now.year + 5, 12, 31),
                      helpText: 'Pilih tanggal masak',
                      cancelText: 'Batal',
                      confirmText: 'Pilih',
                    );
                    if (mounted && selected != null) {
                      setState(() => _dateValue = selected);
                    }
                  },
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.schedule),
            label: Text(_time(_timeValue)),
            onPressed: _saving
                ? null
                : () async {
                    final selected = await showTimePicker(
                      context: context,
                      initialTime: _timeValue,
                      helpText: 'Pilih jam masak',
                      cancelText: 'Batal',
                      confirmText: 'Pilih',
                      builder: (context, child) => MediaQuery(
                        data: MediaQuery.of(context)
                            .copyWith(alwaysUse24HourFormat: true),
                        child: child!,
                      ),
                    );
                    if (mounted && selected != null) {
                      setState(() => _timeValue = selected);
                    }
                  },
          ),
          if (widget.store.android)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ingatkan saya'),
              value: _remind,
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _remind = value),
            ),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Menyimpan…' : 'Simpan jadwal'),
        ),
      ],
    ),
  );
}

class CookingPlansPage extends StatefulWidget {
  const CookingPlansPage({
    super.key,
    required this.store,
    required this.service,
    required this.favorites,
  });
  final CookingPlans store;
  final MealService service;
  final FavoriteRecipes favorites;

  @override
  State<CookingPlansPage> createState() => _CookingPlansPageState();
}

class _CookingPlansPageState extends State<CookingPlansPage> {
  late Future<(List<CookingPlan>, bool)> _results = _load();
  final _legacyRecipes = <String, Future<Meal?>>{};
  bool _busy = false;
  String? _openingRecipe;

  Future<(List<CookingPlan>, bool)> _load() async {
    final plans = await widget.store.loadLocalized();
    return (plans, await widget.store.remindersAllowed());
  }

  Future<Meal?> _findLegacyRecipe(String name) async {
    try {
      return await widget.service.findByTitle(name);
    } on MealApiException {
      return null;
    }
  }

  Future<void> _openRecipe(CookingPlan plan, {required bool retry}) async {
    if (_busy || _openingRecipe != null) return;
    final recipeId = plan.recipeId;
    setState(() {
      _openingRecipe = plan.id;
      if (retry && recipeId == null) {
        _legacyRecipes[plan.name] = _findLegacyRecipe(plan.name);
      }
    });
    try {
      // Only older schedules need to look up the recipe by its saved title.
      final recipe = recipeId == null
          ? await _legacyRecipes[plan.name]
          : Meal.fromJson({
              'idMeal': recipeId,
              'strMeal': plan.name,
              'strMealThumb': plan.imageUrl,
            });
      if (!mounted) return;
      if (recipe == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Resep belum ditemukan. Coba lagi.')),
        );
        return;
      }
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => MealDetailPage(
            meal: recipe,
            service: widget.service,
            plans: widget.store,
            favorites: widget.favorites,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _openingRecipe = null);
    }
  }

  Future<void> _edit(CookingPlan plan, Meal? recipe) async {
    final changed = await openCookingPlanForm(
      context,
      widget.store,
      plan.name,
      plan: plan,
      recipe: recipe,
    );
    if (mounted && changed != null) setState(() => _results = _load());
  }

  Future<void> _remove(CookingPlan plan) async {
    setState(() => _busy = true);
    try {
      await widget.store.remove(plan);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Jadwal gagal dihapus. Coba lagi.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _results = _load();
        });
      }
    }
  }

  Future<void> _confirmRemove(CookingPlan plan) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus jadwal?'),
        content: Text(plan.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (mounted && confirm == true) await _remove(plan);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: pale,
    appBar: AppBar(
      backgroundColor: pale,
      title: const Text(
        'Rencana Masak',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: FutureBuilder(
            future: _results,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _results = _load()),
                    child: const Text('Jadwal gagal dimuat. Coba lagi'),
                  ),
                );
              }
              final (plans, allowed) = snapshot.requireData;
              return ListView(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 32),
                children: [
                  if (!widget.store.android)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 16),
                      child: Text(
                        'Di perangkat ini, jadwal berlaku selama sesi aplikasi. Penyimpanan dan pengingat tersedia di Android.',
                      ),
                    ),
                  if (plans.isEmpty) ...[
                    const SizedBox(height: 48),
                    const Icon(Icons.event_note_outlined, size: 44, color: ink),
                    const SizedBox(height: 16),
                    Text(
                      'Belum ada jadwal',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'Buka detail resep untuk menjadwalkan waktu memasak.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    Center(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cari resep'),
                      ),
                    ),
                  ],
                  for (final plan in plans)
                    FutureBuilder<Meal?>(
                      key: ValueKey(plan.id),
                      future: plan.recipeId == null
                          ? _legacyRecipes.putIfAbsent(
                              plan.name,
                              () => _findLegacyRecipe(plan.name),
                            )
                          : null,
                      builder: (context, recipe) {
                        final disabled = _busy || _openingRecipe != null;
                        return _CookingPlanCard(
                          plan: plan,
                          imageUrl:
                              plan.imageUrl ?? recipe.data?.imageUrl ?? '',
                          remindersAllowed: allowed,
                          opening: _openingRecipe == plan.id,
                          onOpen: disabled
                              ? null
                              : () => _openRecipe(
                                  plan,
                                  retry:
                                      recipe.connectionState ==
                                          ConnectionState.done &&
                                      recipe.data == null,
                                ),
                          onEdit: disabled
                              ? null
                              : () => _edit(plan, recipe.data),
                          onRemove: disabled
                              ? null
                              : () => _confirmRemove(plan),
                        );
                      },
                    ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _CookingPlanCard extends StatelessWidget {
  const _CookingPlanCard({
    required this.plan,
    required this.imageUrl,
    required this.remindersAllowed,
    required this.opening,
    this.onOpen,
    this.onEdit,
    this.onRemove,
  });

  final CookingPlan plan;
  final String imageUrl;
  final bool remindersAllowed;
  final bool opening;
  final VoidCallback? onOpen;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final passed = !plan.when.isAfter(DateTime.now());
    final active = !passed && plan.remind && remindersAllowed;
    final (status, statusIcon) = passed
        ? ('Jadwal berlalu', Icons.history)
        : active
        ? ('Pengingat aktif', Icons.notifications_active_outlined)
        : ('Pengingat nonaktif', Icons.notifications_off_outlined);
    final actionStyle = TextButton.styleFrom(
      foregroundColor: onGreen,
      minimumSize: const Size(48, 48),
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 20),
      color: Colors.white,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: onGreen.withValues(alpha: 0.10)),
      ),
      child: Column(
        children: [
          Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AspectRatio(
                    aspectRatio: 2,
                    child: MealImage.fromUrl(
                      imageUrl: imageUrl,
                      name: plan.name,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          plan.name,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: onGreen,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 12),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: pale,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: SizedBox(
                            width: double.infinity,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              child: Wrap(
                                spacing: 16,
                                runSpacing: 8,
                                children: [
                                  _PlanLabel(
                                    icon: Icons.calendar_today_outlined,
                                    label: _date(plan.when),
                                  ),
                                  _PlanLabel(
                                    icon: Icons.schedule,
                                    label:
                                        'Pukul ${_time(TimeOfDay.fromDateTime(plan.when))}',
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 12,
                          runSpacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            _PlanLabel(
                              icon: statusIcon,
                              label: status,
                              color: active ? onGreen : muted,
                            ),
                            _PlanLabel(
                              icon: Icons.arrow_forward,
                              label: opening ? 'Membuka resep…' : 'Lihat resep',
                              color: onGreen,
                              emphasize: true,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Positioned.fill(
                child: Material(
                  type: MaterialType.transparency,
                  child: Semantics(
                    button: true,
                    label: 'Lihat resep ${plan.name}',
                    child: InkWell(onTap: onOpen),
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    style: actionStyle,
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 19),
                    label: const Text('Ubah'),
                  ),
                  TextButton.icon(
                    style: actionStyle.copyWith(
                      foregroundColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.disabled)
                            ? null
                            : Theme.of(context).colorScheme.error,
                      ),
                    ),
                    onPressed: onRemove,
                    icon: const Icon(Icons.delete_outline, size: 19),
                    label: const Text('Hapus'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanLabel extends StatelessWidget {
  const _PlanLabel({
    required this.icon,
    required this.label,
    this.color = ink,
    this.emphasize = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool emphasize;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 17, color: color),
      const SizedBox(width: 7),
      Flexible(
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    ],
  );
}
