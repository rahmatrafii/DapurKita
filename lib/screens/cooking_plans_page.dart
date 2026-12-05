import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../services/cooking_plans.dart';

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
}) => showDialog<CookingPlan>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _PlanForm(store: store, name: name, plan: plan),
);

class _PlanForm extends StatefulWidget {
  const _PlanForm({required this.store, required this.name, this.plan});
  final CookingPlans store;
  final String name;
  final CookingPlan? plan;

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
  const CookingPlansPage({super.key, required this.store});
  final CookingPlans store;

  @override
  State<CookingPlansPage> createState() => _CookingPlansPageState();
}

class _CookingPlansPageState extends State<CookingPlansPage> {
  late Future<(List<CookingPlan>, bool)> _results = _load();
  bool _busy = false;

  Future<(List<CookingPlan>, bool)> _load() async {
    final plans = await widget.store.load();
    return (plans, await widget.store.remindersAllowed());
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
    appBar: AppBar(title: const Text('Rencana Masak')),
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
                padding: const EdgeInsets.all(24),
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
                    Card(
                      color: pale,
                      margin: const EdgeInsets.only(bottom: 16),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              plan.name,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${_date(plan.when)} · ${_time(TimeOfDay.fromDateTime(plan.when))}',
                            ),
                            const SizedBox(height: 8),
                            Text(
                              plan.when.isBefore(DateTime.now())
                                  ? 'Jadwal berlalu'
                                  : plan.remind && allowed
                                  ? 'Pengingat aktif'
                                  : 'Pengingat nonaktif',
                              style: const TextStyle(color: muted),
                            ),
                            Wrap(
                              spacing: 8,
                              children: [
                                TextButton.icon(
                                  onPressed: _busy
                                      ? null
                                      : () async {
                                          final changed =
                                              await openCookingPlanForm(
                                                context,
                                                widget.store,
                                                plan.name,
                                                plan: plan,
                                              );
                                          if (mounted && changed != null) {
                                            setState(() => _results = _load());
                                          }
                                        },
                                  icon: const Icon(Icons.edit_outlined),
                                  label: const Text('Ubah'),
                                ),
                                TextButton.icon(
                                  onPressed: _busy
                                      ? null
                                      : () => _confirmRemove(plan),
                                  icon: const Icon(Icons.delete_outline),
                                  label: const Text('Hapus'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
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
