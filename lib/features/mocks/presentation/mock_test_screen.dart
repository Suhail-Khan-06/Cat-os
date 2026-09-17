import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/mock_test_repository.dart';
import '../data/mock_debrief_service.dart';
import '../data/mock_debrief_generator.dart';
import '../../../core/services/app_settings_provider.dart';

/// New feature (Section 3): CAT prep lives and dies by mock scores, but the
/// app previously had no way to track them at all.
class MockTestScreen extends ConsumerWidget {
  const MockTestScreen({super.key});

  String _fmtPercentile(double p) {
    // Bug fix: this used to interpolate the raw double directly, so 92.0
    // showed as "92.0%ile" but 92.5 showed as "92.5%ile" -- inconsistent.
    // Always show one decimal place.
    return p.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mocksAsync = ref.watch(mockTestsProvider);

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: AppBar(
        title: Text('Mock Tests', style: GoogleFonts.dmSans(fontWeight: FontWeight.w700)),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.accentPrimary,
        foregroundColor: Colors.black,
        onPressed: () => _showAddMockSheet(context, ref),
        child: const Icon(Icons.add_rounded),
      ),
      body: SafeArea(
        child: mocksAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          // Bug fix: this used to render a totally blank screen with the FAB
          // still floating and no explanation if loading ever failed -- now
          // it says so, with a retry action.
          error: (_, __) => Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                   Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 32),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Couldn\'t load your mock tests.',
                    style: GoogleFonts.dmSans(color: AppColors.textSecondary, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextButton(
                    onPressed: () => ref.invalidate(mockTestsProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
          data: (mocks) {
            if (mocks.isEmpty) {
              return EmptyStateWidget(
                icon: Icons.assignment_outlined,
                title: 'No mock tests logged yet',
                subtitle: 'Log your mock scores to track your\npercentile trend over time.',
                actionLabel: 'Log a mock',
                onAction: () => _showAddMockSheet(context, ref),
              );
            }

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.base),
                  child: _MockTrendCard(mocks: mocks),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                    itemCount: mocks.length,
                    itemBuilder: (context, index) {
                      final mock = mocks[index];
                      final previousMock = index + 1 < mocks.length ? mocks[index + 1] : null;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          DateFormat('MMM d, yyyy').format(mock.date),
                                          style: GoogleFonts.dmSans(
                                              fontSize: 13, fontWeight: FontWeight.w600),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'QA ${mock.qaScore} · VARC ${mock.varcScore} · DILR ${mock.dilrScore}',
                                          style: GoogleFonts.dmSans(
                                              fontSize: 11, color: AppColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        '${_fmtPercentile(mock.overallPercentile)}%ile',
                                        style: GoogleFonts.dmSans(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.accentPrimary,
                                        ),
                                      ),
                                      Text(
                                        '${mock.overallScore} marks',
                                        style: GoogleFonts.dmSans(
                                            fontSize: 11, color: AppColors.textTertiary),
                                      ),
                                    ],
                                  ),
                                  IconButton(
                                    icon:  Icon(Icons.delete_outline_rounded,
                                        size: 18, color: AppColors.textTertiary),
                                    // Bug fix: this used to delete immediately on
                                    // tap with zero confirmation -- one misplaced
                                    // thumb and a logged mock was gone for good.
                                    onPressed: () => _confirmDelete(context, ref, mock),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              // New feature: AI mock debrief. Free and works
                              // with zero setup (heuristic path) -- upgrades
                              // automatically to Gemini if an optional key is
                              // set in Settings.
                              SizedBox(
                                width: double.infinity,
                                child: TextButton.icon(
                                  onPressed: () =>
                                      _showDebriefSheet(context, ref, mock, previousMock),
                                  icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                                  label: const Text('Debrief'),
                                  style: TextButton.styleFrom(
                                    alignment: Alignment.centerLeft,
                                    padding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, MockTest mock) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete mock test?', style: GoogleFonts.dmSans(fontWeight: FontWeight.w700)),
        content: Text(
          'This removes your ${DateFormat('MMM d, yyyy').format(mock.date)} mock '
          '(${_fmtPercentile(mock.overallPercentile)}%ile) permanently.',
          style: GoogleFonts.dmSans(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Delete', style: GoogleFonts.dmSans(color: AppColors.danger)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(mockTestRepositoryProvider).delete(mock.id);
      await ref.read(mockDebriefServiceProvider).delete(mock.id);
      ref.invalidate(mockTestsProvider);
    }
  }

  void _showDebriefSheet(
      BuildContext context, WidgetRef ref, MockTest mock, MockTest? previousMock) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (sheetContext) {
        return _DebriefSheetContent(mock: mock, previousMock: previousMock);
      },
    );
  }

  void _showAddMockSheet(BuildContext context, WidgetRef ref) {
    final percentileController = TextEditingController();
    final overallController = TextEditingController();
    final qaController = TextEditingController();
    final varcController = TextEditingController();
    final dilrController = TextEditingController();
    DateTime selectedDate = DateTime.now();
    String? sumError;
    final noteController = TextEditingController();
    final selectedTags = <String>{};

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (sheetContext) {
        final formKey = GlobalKey<FormState>();

        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: AppSpacing.xl,
                right: AppSpacing.xl,
                top: AppSpacing.xl,
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom + AppSpacing.xl,
              ),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Log a mock test',
                          style: GoogleFonts.dmSans(fontSize: 18, fontWeight: FontWeight.w700)),
                      const SizedBox(height: AppSpacing.base),
                      InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: sheetContext,
                            initialDate: selectedDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now(),
                          );
                          if (picked != null) {
                            setSheetState(() => selectedDate = picked);
                          }
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            labelText: 'Date',
                          ),
                          child: Text(DateFormat('MMM d, yyyy').format(selectedDate)),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: percentileController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          labelText: 'Overall percentile',
                          hintText: 'e.g. 92.5',
                        ),
                        // Bug fix: previously unvalidated, so a typo like
                        // "925" (missing the decimal) or a negative number
                        // saved without complaint and quietly wrecked the
                        // trend chart.
                        validator: (value) {
                          final parsed = double.tryParse((value ?? '').trim());
                          if (parsed == null) return 'Enter a percentile';
                          if (parsed < 0 || parsed > 100) return 'Must be 0–100';
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: overallController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          labelText: 'Overall score',
                          hintText: 'Out of 204',
                        ),
                        validator: (value) {
                          final parsed = int.tryParse((value ?? '').trim());
                          if (parsed == null) return 'Required';
                          if (parsed < 0) return 'Can\'t be negative';
                          if (parsed > 204) return 'Max is 204';
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Sectional scores (optional)',
                        style: GoogleFonts.dmSans(fontSize: 11, color: AppColors.textTertiary),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _SectionalScoreField(
                              controller: qaController,
                              label: 'QA',
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: _SectionalScoreField(
                              controller: varcController,
                              label: 'VARC',
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: _SectionalScoreField(
                              controller: dilrController,
                              label: 'DILR',
                            ),
                          ),
                        ],
                      ),
                      // Cross-field check: if all three sectional scores are
                      // filled in, they must add up to the overall score --
                      // otherwise the sectional breakdown is internally
                      // inconsistent with the total you logged.
                      if (sumError != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          sumError!,
                          style: GoogleFonts.dmSans(fontSize: 12, color: AppColors.danger),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'What happened? (optional)',
                        style: GoogleFonts.dmSans(fontSize: 11, color: AppColors.textTertiary),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: kMockDebriefTags.map((tag) {
                          final isSelected = selectedTags.contains(tag);
                          return AppChip(
                            label: tag,
                            isSelected: isSelected,
                            onTap: () => setSheetState(() {
                              if (isSelected) {
                                selectedTags.remove(tag);
                              } else {
                                selectedTags.add(tag);
                              }
                            }),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        controller: noteController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'Anything specific worth remembering about this attempt?',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      SizedBox(
                        width: double.infinity,
                        child: PrimaryButton(
                          label: 'Save mock',
                          onPressed: () async {
                            if (!(formKey.currentState?.validate() ?? false)) {
                              return;
                            }

                            final percentile = double.parse(percentileController.text.trim());
                            final overall = int.parse(overallController.text.trim());
                            // Sectional fields are optional -- blank means
                            // "not tracked" and defaults to 0. But if the
                            // user DID type something, it must be a valid,
                            // non-negative number, or the field's own
                            // validator (below) blocks the save instead of
                            // silently zeroing a typo.
                            final qaText = qaController.text.trim();
                            final varcText = varcController.text.trim();
                            final dilrText = dilrController.text.trim();
                            final qa = int.tryParse(qaText) ?? 0;
                            final varc = int.tryParse(varcText) ?? 0;
                            final dilr = int.tryParse(dilrText) ?? 0;

                            // Only enforce the sum check when all three
                            // sectional fields are actually filled in --
                            // can't meaningfully check a partial breakdown.
                            final allSectionalFilled =
                                qaText.isNotEmpty && varcText.isNotEmpty && dilrText.isNotEmpty;

                            if (allSectionalFilled && (qa + varc + dilr) != overall) {
                              setSheetState(() {
                                sumError =
                                    'QA + VARC + DILR ($qa + $varc + $dilr = ${qa + varc + dilr}) '
                                    'doesn\'t match overall score ($overall)';
                              });
                              return;
                            }

                            if (sumError != null) {
                              setSheetState(() => sumError = null);
                            }

                            final mockId = DateTime.now().millisecondsSinceEpoch.toString();

                            await ref.read(mockTestRepositoryProvider).add(
                                  MockTest(
                                    id: mockId,
                                    date: selectedDate,
                                    overallPercentile: percentile,
                                    overallScore: overall,
                                    qaScore: qa,
                                    varcScore: varc,
                                    dilrScore: dilr,
                                  ),
                                );

                            if (selectedTags.isNotEmpty || noteController.text.trim().isNotEmpty) {
                              await ref.read(mockDebriefServiceProvider).setInput(
                                    mockId,
                                    tags: selectedTags.toList(),
                                    note: noteController.text.trim(),
                                  );
                            }

                            ref.invalidate(mockTestsProvider);

                            if (sheetContext.mounted) Navigator.pop(sheetContext);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _SectionalScoreField extends StatelessWidget {
  final TextEditingController controller;
  final String label;

  const _SectionalScoreField({required this.controller, required this.label});

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        border: const OutlineInputBorder(),
        labelText: label,
      ),
      // Bug fix: sectional fields are optional (blank -> defaults to 0 in
      // the save handler), but previously ANY non-numeric input -- blank
      // or a typo like "9O" -- silently became 0 with no feedback. Now
      // blank is fine, but a non-empty, invalid, or negative value is
      // rejected instead of quietly zeroed.
      validator: (value) {
        final text = (value ?? '').trim();
        if (text.isEmpty) return null;
        final parsed = int.tryParse(text);
        if (parsed == null) return 'Invalid';
        if (parsed < 0) return 'Negative';
        return null;
      },
    );
  }
}

class _DebriefSheetContent extends ConsumerStatefulWidget {
  final MockTest mock;
  final MockTest? previousMock;

  const _DebriefSheetContent({required this.mock, required this.previousMock});

  @override
  ConsumerState<_DebriefSheetContent> createState() => _DebriefSheetContentState();
}

class _DebriefSheetContentState extends ConsumerState<_DebriefSheetContent> {
  MockDebriefRecord? _record;
  bool _loading = true;
  bool _generating = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final record = await ref.read(mockDebriefServiceProvider).get(widget.mock.id);
    if (mounted) {
      setState(() {
        _record = record;
        _loading = false;
      });
    }
  }

  Future<void> _generate() async {
    setState(() => _generating = true);

    final settings = ref.read(appSettingsProvider);
    final result = await MockDebriefGenerator().generate(
      current: widget.mock,
      previous: widget.previousMock,
      tags: _record?.tags ?? [],
      note: _record?.note ?? '',
      geminiApiKey: settings.geminiApiKey,
    );

    await ref.read(mockDebriefServiceProvider).setDebrief(
          widget.mock.id,
          text: result.text,
          source: result.source,
        );

    if (mounted) {
      setState(() {
        _record = (_record ?? const MockDebriefRecord()).copyWith(
          debriefText: result.text,
          debriefSource: result.source,
        );
        _generating = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                 Icon(Icons.auto_awesome_rounded, size: 18, color: AppColors.accentPrimary),
                const SizedBox(width: AppSpacing.sm),
                Text('Mock Debrief', style: GoogleFonts.dmSans(fontSize: 18, fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: AppSpacing.base),
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else if (_record?.debriefText != null) ...[
              Text(
                _record!.debriefText!,
                style: GoogleFonts.dmSans(fontSize: 14, color: AppColors.textPrimary, height: 1.5),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                _record!.debriefSource == 'ai'
                    ? 'Generated with Gemini'
                    : 'Generated locally · free, no API used',
                style: GoogleFonts.dmSans(fontSize: 11, color: AppColors.textTertiary),
              ),
              const SizedBox(height: AppSpacing.base),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: _generating ? null : _generate,
                  child: Text(_generating ? 'Regenerating…' : 'Regenerate'),
                ),
              ),
            ] else ...[
              Text(
                'Free, and works with zero setup -- it reads your tags and '
                'score changes vs. your last mock. Add an optional free-tier '
                'Gemini key in Settings for a debrief that reasons over your '
                'notes too.',
                style: GoogleFonts.dmSans(fontSize: 13, color: AppColors.textSecondary, height: 1.5),
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: PrimaryButton(
                  label: _generating ? 'Generating…' : 'Generate debrief',
                  onPressed: _generating ? null : _generate,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MockTrendCard extends StatelessWidget {
  final List<MockTest> mocks;
  const _MockTrendCard({required this.mocks});

  String _fmtPercentile(double p) => p.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final sorted = mocks.reversed.toList(); // oldest to newest for trend
    final latest = sorted.last;
    final best = sorted.reduce(
        (a, b) => a.overallPercentile > b.overallPercentile ? a : b);
    final trend = sorted.length > 1
        ? latest.overallPercentile - sorted[sorted.length - 2].overallPercentile
        : 0.0;

    return ColorCard(
      color: AppColors.cardPurple,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Latest', style: GoogleFonts.dmSans(fontSize: 11, color: AppColors.textSecondary)),
                Text(
                  '${_fmtPercentile(latest.overallPercentile)}%ile',
                  style: GoogleFonts.dmSans(fontSize: 24, fontWeight: FontWeight.w700),
                ),
                if (trend != 0)
                  Text(
                    '${trend > 0 ? '+' : ''}${trend.toStringAsFixed(1)} vs last',
                    style: GoogleFonts.dmSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: trend > 0 ? AppColors.success : AppColors.danger,
                    ),
                  ),
              ],
            ),
          ),
          Container(width: 1, height: 40, color: AppColors.borderDefault),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: AppSpacing.base),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Best', style: GoogleFonts.dmSans(fontSize: 11, color: AppColors.textSecondary)),
                  Text(
                    '${_fmtPercentile(best.overallPercentile)}%ile',
                    style: GoogleFonts.dmSans(
                        fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.accentPrimary),
                  ),
                  Text('${mocks.length} logged', style: GoogleFonts.dmSans(fontSize: 11, color: AppColors.textTertiary)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
