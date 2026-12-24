import 'package:flutter/material.dart';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/dose_service.dart';
import '../utils/theme.dart';
import '../widgets/widgets.dart';
import '../l10n/app_localizations.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return ValueListenableBuilder(
      valueListenable: Hive.box<Medicine>('medicines').listenable(),
      builder: (ctx, Box<Medicine> medBox, _) => ValueListenableBuilder(
        valueListenable: Hive.box<DoseLog>('dose_logs').listenable(),
        builder: (ctx, Box<DoseLog> logBox, _) {
          final today = DateTime.now();
          final meds = medBox.values.where((m) => m.isActive).toList();
          final todayLogs = logBox.values.where((l) {
            final d = l.scheduledTime;
            return d.year == today.year && d.month == today.month && d.day == today.day;
          }).toList();

          final done   = todayLogs.where((l) => l.status == 'done').length;
          final missed = todayLogs.where((l) => l.status == 'missed').length;
          final total  = todayLogs.length;
          final pct    = total > 0 ? (done / total * 100).round() : 0;

          // streak
          int streak = 0;
          DateTime check = DateTime(today.year, today.month, today.day).subtract(const Duration(days: 1));
          while (true) {
            final dayLogs = logBox.values.where((l) {
              final d = l.scheduledTime;
              return d.year == check.year && d.month == check.month && d.day == check.day;
            }).toList();
            if (dayLogs.isEmpty) break;
            final allDone = dayLogs.every((l) => l.status == 'done');
            if (!allDone) break;
            streak++;
            check = check.subtract(const Duration(days: 1));
          }

          // low stock
          final lowStock = meds.where((m) => m.stockCount <= m.refillAlert).toList();

          return Scaffold(
            backgroundColor: kBg,
            body: SafeArea(
              child: CustomScrollView(slivers: [
                SliverAppBar(
                  pinned: true,
                  backgroundColor: kBg,
                  title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.appName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: kText)),
                    Text(DateFormat('EEEE, d MMM').format(today), style: const TextStyle(fontSize: 11, color: kTextMuted)),
                  ]),
                  actions: [
                    IconButton(icon: const Icon(Icons.notifications_outlined), onPressed: () {}),
                  ],
                ),
                SliverPadding(
                  padding: const EdgeInsets.all(16),
                  sliver: SliverList(delegate: SliverChildListDelegate([

                    // ── Streak card ──
                    Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft, end: Alignment.bottomRight,
                          colors: [Color(0xFF1A1040), Color(0xFF0F1725)],
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFF2A1F5A)),
                      ),
                      padding: const EdgeInsets.all(16),
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Row(children: [
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('🔥 ${l.streak}', style: const TextStyle(fontSize: 11, color: kAccent2)),
                          Text('$streak ${l.days}', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: kText)),
                        ])),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(l.today, style: const TextStyle(fontSize: 11, color: kGreen)),
                          Text('$pct%', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: kGreen)),
                          Text('$done/$total ${l.doses}', style: const TextStyle(fontSize: 10, color: kTextMuted)),
                        ]),
                      ]),
                    ),

                    // ── Alerts ──
                    if (missed >= 3) _alertTile(
                      color: kRed, bgColor: const Color(0xFF2B1414),
                      icon: Icons.warning_rounded,
                      text: '⚠️ $missed ${l.missedAlert3}',
                    ),
                    if (missed == 2) _alertTile(
                      color: kAmber, bgColor: const Color(0xFF2B2010),
                      icon: Icons.info_outline_rounded,
                      text: l.missedWarning2,
                    ),
                    for (final m in lowStock) _alertTile(
                      color: kBlue, bgColor: const Color(0xFF1A2E4A),
                      icon: Icons.inventory_2_outlined,
                      text: '${m.name} — ${l.lowStockWarning(m.stockCount)}',
                    ),

                    // ── Today's schedule ──
                    SectionHeader(l.todaySchedule),
                    if (meds.isEmpty)
                      Center(child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(l.noMedicines,
                          textAlign: TextAlign.center, style: const TextStyle(color: kTextMuted)),
                      )),
                    for (final m in meds) _MedicineTodayCard(medicine: m, logs: todayLogs),

                  ])),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }

  Widget _alertTile({required Color color, required Color bgColor, required IconData icon, required String text}) =>
    Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(10), border: Border.all(color: color.withOpacity(.3))),
      child: Row(children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: TextStyle(fontSize: 12, color: color))),
      ]),
    );
}

class _MedicineTodayCard extends StatelessWidget {
  final Medicine medicine;
  final List<DoseLog> logs;
  const _MedicineTodayCard({required this.medicine, required this.logs});

  @override
  Widget build(BuildContext context) {
    final medLogs = logs.where((l) => l.medicineId == medicine.id).toList()
      ..sort((a, b) => a.scheduledTime.compareTo(b.scheduledTime));
    final done = medLogs.where((l) => l.status == 'done').length;
    final total = medLogs.length;
    final statusText = done == 0 ? 'Pending' : (done == total ? 'Done' : 'Partial');

    return AppCard(
      child: Row(children: [
        Container(
          width: 8, height: 48,
          decoration: BoxDecoration(
            color: kMedColors[medicine.colorIndex % kMedColors.length],
            borderRadius: BorderRadius.circular(4),
          ),
          margin: const EdgeInsets.only(right: 10),
        ),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${medicine.name} ${medicine.dosage}${medicine.unit}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: kText)),
          Text('${medicine.form} · ${medicine.mealInstruction}',
            style: const TextStyle(fontSize: 11, color: kTextMuted)),
          const SizedBox(height: 4),
          // Tap a time to mark that dose as taken, tap again to undo
          Wrap(spacing: 6, runSpacing: 2, children: [
            for (final log in medLogs)
              FilterChip(
                label: Text(DateFormat('h:mm a').format(log.scheduledTime)),
                labelStyle: TextStyle(fontSize: 12, color: log.status == 'done' ? kGreen : kTextSub),
                selected: log.status == 'done',
                checkmarkColor: kGreen,
                backgroundColor: kCard,
                selectedColor: const Color(0xFF112B1E),
                side: const BorderSide(color: kBorder),
                onSelected: (_) => DoseService().toggle(log),
              ),
          ]),
        ])),
        if (statusText == 'Done') StatusChip.done()
        else if (statusText == 'Partial') StatusChip('$done/$total', bg: const Color(0xFF2B2010), fg: kAmber)
        else StatusChip.pending(),
      ]),
    );
  }
}
