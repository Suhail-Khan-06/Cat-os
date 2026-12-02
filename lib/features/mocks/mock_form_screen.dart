import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/format.dart';
import '../../core/ids.dart';
import '../../core/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/time/day_utils.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/controls.dart';
import 'mock_test.dart';
import 'mocks_provider.dart';

class MockFormScreen extends ConsumerStatefulWidget {
  const MockFormScreen({super.key, this.existing});
  final MockTest? existing;

  @override
  ConsumerState<MockFormScreen> createState() => _MockFormScreenState();
}

class _MockFormScreenState extends ConsumerState<MockFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _total;
  late final TextEditingController _percentile;
  late final TextEditingController _qa;
  late final TextEditingController _varc;
  late final TextEditingController _dilr;
  late final TextEditingController _note;
  late DateTime _date;
  late Set<String> _tags;
  bool _saving = false;
  String? _formError;

  @override
  void initState() {
    super.initState();
    final m = widget.existing;
    String s(double? v) => v == null ? '' : formatScore(v);
    _name = TextEditingController(text: m?.name ?? '');
    _total = TextEditingController(text: s(m?.totalScore));
    _percentile = TextEditingController(text: s(m?.percentile));
    _qa = TextEditingController(text: s(m?.qaScore));
    _varc = TextEditingController(text: s(m?.varcScore));
    _dilr = TextEditingController(text: s(m?.dilrScore));
    _note = TextEditingController(text: m?.note ?? '');
    _date = m?.takenOn ?? ref.read(todayProvider);
    _tags = {...?m?.tags};
  }

  @override
  void dispose() {
    for (final c in [_name, _total, _percentile, _qa, _varc, _dilr, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  static final _numberFormatter =
      FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]'));

  String? _validateNumber(String? v, {double? min, double? max}) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return null;
    final d = double.tryParse(t);
    if (d == null) return 'Enter a number';
    if (min != null && d < min) return 'Min ${formatScore(min)}';
    if (max != null && d > max) return 'Max ${formatScore(max)}';
    return null;
  }

  double? _parse(TextEditingController c) {
    final t = c.text.trim();
    return t.isEmpty ? null : double.tryParse(t);
  }

  Future<void> _pickDate() async {
    final today = ref.read(todayProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(today) ? today : _date,
      firstDate: DateTime(today.year - 3),
      lastDate: today,
      helpText: 'Date you took the mock',
    );
    if (picked != null) setState(() => _date = dayOf(picked));
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _formError = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final total = _parse(_total);
    final pct = _parse(_percentile);
    final qa = _parse(_qa);
    final varc = _parse(_varc);
    final dilr = _parse(_dilr);
    if ([total, pct, qa, varc, dilr].every((v) => v == null)) {
      setState(() => _formError = 'Enter at least a score or a percentile.');
      return;
    }

    setState(() => _saving = true);
    final now = DateTime.now();
    final existing = widget.existing;
    final mock = MockTest(
      id: existing?.id ?? newId(),
      name: _name.text.trim(),
      takenOn: _date,
      totalScore: total,
      percentile: pct,
      qaScore: qa,
      varcScore: varc,
      dilrScore: dilr,
      tags: kMockTags.where(_tags.contains).toList(),
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(mocksProvider.notifier).save(mock);
      navigator.pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessageOn(messenger, 'Could not save the mock. Try again.');
    }
  }

  Widget _numberField(
    TextEditingController c,
    String label, {
    double? min,
    double? max,
  }) {
    return TextFormField(
      controller: c,
      enabled: !_saving,
      keyboardType:
          const TextInputType.numberWithOptions(decimal: true, signed: true),
      inputFormatters: [_numberFormatter],
      decoration: InputDecoration(labelText: label),
      validator: (v) => _validateNumber(v, min: min, max: max),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final editing = widget.existing != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit mock' : 'Log a mock'),
        leadingWidth: 56,
      ),
      body: SafeArea(
        child: ContentColumn(
          child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Gap.screen, Gap.sm, Gap.screen, Gap.xxl),
            children: [
              TextFormField(
                controller: _name,
                enabled: !_saving,
                maxLength: 60,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Mock name',
                  hintText: 'e.g. Mock 12',
                  counterText: '',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Give this mock a name' : null,
              ),
              const SizedBox(height: Gap.md),
              OutlinedButton.icon(
                onPressed: _saving ? null : _pickDate,
                icon: const Icon(Icons.event_rounded),
                label: Text(DateFormat('EEE, d MMM yyyy').format(_date)),
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                ),
              ),
              const SizedBox(height: Gap.xl),
              Text('Overall', style: context.text.headlineSmall),
              const SizedBox(height: Gap.md),
              Row(
                children: [
                  Expanded(
                      child: _numberField(_total, 'Total score', min: -1000, max: 1000)),
                  const SizedBox(width: Gap.md),
                  Expanded(
                      child: _numberField(_percentile, 'Percentile', min: 0, max: 100)),
                ],
              ),
              const SizedBox(height: Gap.xl),
              Text('Section scores', style: context.text.headlineSmall),
              const SizedBox(height: Gap.xs),
              Text('Optional. Negative marking means scores can be low or negative.',
                  style: context.text.bodySmall),
              const SizedBox(height: Gap.md),
              Row(
                children: [
                  Expanded(child: _numberField(_varc, 'VARC', min: -1000, max: 1000)),
                  const SizedBox(width: Gap.md),
                  Expanded(child: _numberField(_dilr, 'DILR', min: -1000, max: 1000)),
                  const SizedBox(width: Gap.md),
                  Expanded(child: _numberField(_qa, 'QA', min: -1000, max: 1000)),
                ],
              ),
              const SizedBox(height: Gap.xl),
              Text('What went wrong?', style: context.text.headlineSmall),
              const SizedBox(height: Gap.md),
              Wrap(
                spacing: Gap.sm,
                children: [
                  for (final t in kMockTags)
                    ChoiceTag(
                      label: t,
                      selected: _tags.contains(t),
                      onTap: _saving
                          ? null
                          : () => setState(() {
                                if (!_tags.add(t)) _tags.remove(t);
                              }),
                    ),
                ],
              ),
              const SizedBox(height: Gap.lg),
              TextFormField(
                controller: _note,
                enabled: !_saving,
                maxLines: 3,
                maxLength: 400,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  hintText: 'Where did you lose marks? What will you change?',
                ),
              ),
              if (_formError != null) ...[
                const SizedBox(height: Gap.sm),
                Text(_formError!,
                    style: context.text.bodyMedium!.copyWith(color: p.danger)),
              ],
              const SizedBox(height: Gap.lg),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const ButtonSpinner()
                    : Text(editing ? 'Save changes' : 'Save mock'),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}
