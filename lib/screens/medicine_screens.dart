import 'package:flutter/material.dart';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../services/dose_service.dart';
import '../services/notification_service.dart';
import '../utils/theme.dart';
import '../widgets/widgets.dart';

const _uuid = Uuid();

// ═══════════════════════════════════════════════════════════════════════════
// Medicine List Screen
// ═══════════════════════════════════════════════════════════════════════════

class MedicineListScreen extends StatefulWidget {
  const MedicineListScreen({super.key});
  @override
  State<MedicineListScreen> createState() => _MedicineListScreenState();
}

class _MedicineListScreenState extends State<MedicineListScreen> {
  final _search = TextEditingController();
  int _filterIdx = 0;
  final _filters = ['All', 'Morning', 'Afternoon', 'Evening', 'Night'];

  bool _timeInRange(String t, int filterIdx) {
    final h = int.tryParse(t.split(':')[0]) ?? 0;
    return switch (filterIdx) {
      1 => h >= 5  && h < 12,
      2 => h >= 12 && h < 17,
      3 => h >= 17 && h < 21,
      4 => h >= 21 || h < 5,
      _ => true,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(title: const Text('My Medicines')),
      floatingActionButton: FloatingActionButton(
        backgroundColor: kAccent,
        onPressed: () => _openAdd(context),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: ValueListenableBuilder(
        valueListenable: Hive.box<Medicine>('medicines').listenable(),
        builder: (_, Box<Medicine> box, __) {
          var meds = box.values.toList();
          final q = _search.text.trim().toLowerCase();
          if (q.isNotEmpty) meds = meds.where((m) => m.name.toLowerCase().contains(q)).toList();
          if (_filterIdx > 0) meds = meds.where((m) => m.times.any((t) => _timeInRange(t, _filterIdx))).toList();

          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Search medicines...',
                  prefixIcon: Icon(Icons.search, size: 18, color: kTextMuted),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: FilterTabs(tabs: _filters, selected: _filterIdx,
                onChanged: (i) => setState(() => _filterIdx = i)),
            ),
            Expanded(
              child: meds.isEmpty
                ? const Center(child: Text('কোনো medicine নেই।', style: TextStyle(color: kTextMuted)))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                    itemCount: meds.length,
                    itemBuilder: (_, i) => _MedicineCard(
                      medicine: meds[i],
                      onEdit: () => _openEdit(context, meds[i]),
                    ),
                  ),
            ),
          ]);
        },
      ),
    );
  }

  void _openAdd(BuildContext ctx) => Navigator.push(ctx, MaterialPageRoute(builder: (_) => const AddMedicineScreen()));
  void _openEdit(BuildContext ctx, Medicine m) => Navigator.push(ctx, MaterialPageRoute(builder: (_) => AddMedicineScreen(editing: m)));
}

// ─── Medicine Card widget ────────────────────────────────────────────────

class _MedicineCard extends StatelessWidget {
  final Medicine medicine;
  final VoidCallback onEdit;
  const _MedicineCard({required this.medicine, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final c = kMedColors[medicine.colorIndex % kMedColors.length];
    final lowStock = medicine.stockCount <= medicine.refillAlert;

    return AppCard(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 6, height: 58,
          decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
          margin: const EdgeInsets.only(right: 10),
        ),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${medicine.name} ${medicine.dosage}${medicine.unit}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: kText)),
          Text('${medicine.form} · ${medicine.mealInstruction}',
            style: const TextStyle(fontSize: 11, color: kTextMuted)),
          const SizedBox(height: 5),
          Wrap(spacing: 4, runSpacing: 4, children: [
            ...medicine.times.map((t) => _pill(formatTimeStr(t), const Color(0xFF1E1640), kAccent2)),
            _pill('Stock: ${medicine.stockCount}',
              lowStock ? const Color(0xFF2B1414) : const Color(0xFF112B1E),
              lowStock ? kRed : kGreen),
          ]),
        ])),
        const SizedBox(width: 6),
        Column(children: [
          _iconBtn(Icons.edit_outlined, const Color(0xFF1A2E4A), kBlue, onEdit),
          const SizedBox(height: 4),
          _iconBtn(Icons.delete_outline_rounded, const Color(0xFF2B1414), kRed, () async {
            final ok = await showDeleteDialog(context,
              title: 'Delete Medicine?',
              subtitle: '${medicine.name} এবং এর সমস্ত dose history মুছে যাবে।',
            );
            if (ok) {
              final logBox = Hive.box<DoseLog>('dose_logs');
              final toDelete = logBox.values.where((l) => l.medicineId == medicine.id).map((l) => l.key).toList();
              for (final k in toDelete) await logBox.delete(k);
              await medicine.delete();
            }
          }),
        ]),
      ]),
    );
  }

  Widget _pill(String t, Color bg, Color fg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
    child: Text(t, style: TextStyle(fontSize: 10, color: fg, fontWeight: FontWeight.w500)),
  );

  Widget _iconBtn(IconData icon, Color bg, Color fg, VoidCallback onTap) =>
    GestureDetector(onTap: onTap, child: Container(
      width: 28, height: 28,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Icon(icon, size: 14, color: fg),
    ));
}

// ═══════════════════════════════════════════════════════════════════════════
// Add / Edit Medicine Screen
// ═══════════════════════════════════════════════════════════════════════════

class AddMedicineScreen extends StatefulWidget {
  final Medicine? editing;
  const AddMedicineScreen({super.key, this.editing});
  @override
  State<AddMedicineScreen> createState() => _AddMedicineScreenState();
}

class _AddMedicineScreenState extends State<AddMedicineScreen> {
  final _formKey   = GlobalKey<FormState>();
  final _nameCtrl  = TextEditingController();
  final _dosCtrl   = TextEditingController();
  final _drCtrl    = TextEditingController();
  final _noteCtrl  = TextEditingController();
  final _stockCtrl = TextEditingController(text: '30');
  final _refCtrl   = TextEditingController(text: '7');

  String _unit  = 'mg';
  String _form  = 'Tablet';
  String _meal  = 'After meal';
  List<String> _times = [];
  int  _colorIdx = 0;
  bool _isActive = true;

  @override
  void initState() {
    super.initState();
    final m = widget.editing;
    if (m != null) {
      _nameCtrl.text  = m.name;
      _dosCtrl.text   = m.dosage;
      _drCtrl.text    = m.doctorName;
      _noteCtrl.text  = m.note;
      _stockCtrl.text = m.stockCount.toString();
      _refCtrl.text   = m.refillAlert.toString();
      _unit      = m.unit;
      _form      = m.form;
      _meal      = m.mealInstruction;
      _times     = List.from(m.times);
      _colorIdx  = m.colorIndex;
      _isActive  = m.isActive;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.editing != null;
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(title: Text(isEdit ? 'Edit Medicine' : 'Add Medicine')),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(16), children: [

          // colour picker
          const SectionHeader('Color'),
          Wrap(spacing: 8, runSpacing: 8, children: List.generate(kMedColors.length, (i) =>
            GestureDetector(
              onTap: () => setState(() => _colorIdx = i),
              child: Container(
                width: 28, height: 28,
                decoration: BoxDecoration(
                  color: kMedColors[i], shape: BoxShape.circle,
                  border: Border.all(color: _colorIdx == i ? Colors.white : Colors.transparent, width: 2),
                ),
                child: _colorIdx == i ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
              ),
            ),
          )),
          const SizedBox(height: 14),

          _lbl('Medicine Name *'),
          TextFormField(controller: _nameCtrl, validator: (v) => v!.isEmpty ? 'Required' : null,
            decoration: const InputDecoration(hintText: 'e.g. Metformin')),
          const SizedBox(height: 12),

          _lbl('Dosage *'),
          Row(children: [
            Expanded(child: TextFormField(controller: _dosCtrl, keyboardType: TextInputType.number,
              validator: (v) => v!.isEmpty ? 'Required' : null,
              decoration: const InputDecoration(hintText: 'Amount'))),
            const SizedBox(width: 8),
            SizedBox(width: 90, child: DropdownButtonFormField<String>(
              value: _unit, dropdownColor: kCard,
              items: kDosageUnits.map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
              onChanged: (v) => setState(() => _unit = v!),
              decoration: const InputDecoration(),
            )),
          ]),
          const SizedBox(height: 12),

          _lbl('Medicine Form'),
          DropdownButtonFormField<String>(
            value: _form, dropdownColor: kCard,
            items: kMedicineForms.map((f) => DropdownMenuItem(value: f, child: Text(f))).toList(),
            onChanged: (v) => setState(() => _form = v!),
            decoration: const InputDecoration(),
          ),
          const SizedBox(height: 12),

          _lbl('Meal Instruction'),
          DropdownButtonFormField<String>(
            value: _meal, dropdownColor: kCard,
            items: kMealInstructions.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
            onChanged: (v) => setState(() => _meal = v!),
            decoration: const InputDecoration(),
          ),
          const SizedBox(height: 12),

          _lbl('Schedule Times'),
          Wrap(spacing: 6, runSpacing: 6, children: [
            ..._times.asMap().entries.map((e) => InputChip(
              label: Text(formatTimeStr(e.value), style: const TextStyle(fontSize: 11, color: kAccent2)),
              backgroundColor: const Color(0xFF1E1640),
              side: const BorderSide(color: kAccent),
              deleteIcon: const Icon(Icons.close, size: 13, color: kAccent2),
              onDeleted: () => setState(() => _times.removeAt(e.key)),
            )),
            ActionChip(
              label: const Text('+ Add Time', style: TextStyle(fontSize: 11, color: kAccent)),
              backgroundColor: kCard,
              side: const BorderSide(color: kAccent),
              onPressed: () async {
                final t = await pickTimeString(context);
                if (t != null) setState(() { _times.add(t); _times.sort(); });
              },
            ),
          ]),
          const SizedBox(height: 12),

          Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _lbl('Stock Count'),
              TextFormField(controller: _stockCtrl, keyboardType: TextInputType.number,
                decoration: const InputDecoration()),
            ])),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _lbl('Refill Alert at'),
              TextFormField(controller: _refCtrl, keyboardType: TextInputType.number,
                decoration: const InputDecoration()),
            ])),
          ]),
          const SizedBox(height: 12),

          _lbl('Doctor Name'),
          TextFormField(controller: _drCtrl, decoration: const InputDecoration(hintText: 'Optional')),
          const SizedBox(height: 12),

          _lbl('Notes'),
          TextFormField(controller: _noteCtrl, maxLines: 3,
            decoration: const InputDecoration(hintText: 'Optional notes')),
          const SizedBox(height: 24),

          ElevatedButton(
            onPressed: _save,
            style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            child: Text(isEdit ? 'Update Medicine' : 'Save Medicine'),
          ),
          if (isEdit) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF4B1C1C)),
                foregroundColor: kRed,
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () async {
                final ok = await showDeleteDialog(context,
                  title: 'Delete Medicine?',
                  subtitle: '${widget.editing!.name} permanently মুছে যাবে।',
                );
                if (ok && mounted) {
                  await widget.editing!.delete();
                  Navigator.pop(context);
                }
              },
              child: const Text('Delete Medicine'),
            ),
          ],
          const SizedBox(height: 32),
        ]),
      ),
    );
  }

  Widget _lbl(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(t, style: const TextStyle(fontSize: 12, color: kTextSub)),
  );

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_times.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('কমপক্ষে একটি time যোগ করুন')));
      return;
    }
    final box = Hive.box<Medicine>('medicines');
    final m = widget.editing ?? Medicine(id: _uuid.v4(), name: '', dosage: '', times: []);
    m
      ..name            = _nameCtrl.text.trim()
      ..dosage          = _dosCtrl.text.trim()
      ..unit            = _unit
      ..form            = _form
      ..mealInstruction = _meal
      ..times           = List.from(_times)
      ..stockCount      = int.tryParse(_stockCtrl.text) ?? 30
      ..refillAlert     = int.tryParse(_refCtrl.text) ?? 7
      ..doctorName      = _drCtrl.text.trim()
      ..note            = _noteCtrl.text.trim()
      ..colorIndex      = _colorIdx
      ..isActive        = _isActive;

    if (widget.editing != null) {
      await m.save();
    } else {
      await box.add(m);
    }
    await DoseService().sync();
    // Re-schedule all notifications after any medicine change
    await NotificationService().scheduleAllMedicines();
    if (mounted) Navigator.pop(context);
  }
}
