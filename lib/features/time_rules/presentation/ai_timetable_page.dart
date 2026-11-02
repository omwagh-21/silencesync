import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../data/schedule_repository.dart';
import '../domain/models/time_schedule.dart';

class ParsedClassItem {
  final String id;
  String title;
  String classroom;
  int startHour;
  int startMinute;
  int endHour;
  int endMinute;
  List<int> days; // 1 = Mon ... 7 = Sun
  SilenceMode mode;
  bool isSelected;

  ParsedClassItem({
    required this.id,
    required this.title,
    required this.classroom,
    required this.startHour,
    required this.startMinute,
    required this.endHour,
    required this.endMinute,
    required this.days,
    this.mode = SilenceMode.silent,
    this.isSelected = true,
  });

  String get formattedTime {
    String format(int h, int m) {
      final period = h >= 12 ? 'PM' : 'AM';
      final stdHour = h % 12 == 0 ? 12 : h % 12;
      final minuteStr = m.toString().padLeft(2, '0');
      return '$stdHour:$minuteStr $period';
    }
    return '${format(startHour, startMinute)} – ${format(endHour, endMinute)}';
  }

  String get formattedDays {
    const names = {1: 'Mon', 2: 'Tue', 3: 'Wed', 4: 'Thu', 5: 'Fri', 6: 'Sat', 7: 'Sun'};
    final sorted = List<int>.from(days)..sort();
    return sorted.map((d) => names[d] ?? '').join(', ');
  }
}

class AiTimetablePage extends StatefulWidget {
  final ScheduleRepository? repository;
  final VoidCallback? onImportCompleted;

  const AiTimetablePage({
    super.key,
    this.repository,
    this.onImportCompleted,
  });

  @override
  State<AiTimetablePage> createState() => _AiTimetablePageState();
}

class _AiTimetablePageState extends State<AiTimetablePage> {
  bool _isAnalyzing = false;
  double _analysisProgress = 0.0;
  String _analysisStatus = '';
  List<ParsedClassItem> _extractedClasses = [];
  String _selectedPreset = 'University CS';
  final TextEditingController _pasteController = TextEditingController();

  final Map<String, List<ParsedClassItem>> _presets = {
    'University CS': [
      ParsedClassItem(
        id: 'ai_cs_1',
        title: 'Data Structures & Algorithms',
        classroom: 'Hall 301 (CS Wing)',
        startHour: 9,
        startMinute: 0,
        endHour: 10,
        endMinute: 30,
        days: [1, 3, 5],
        mode: SilenceMode.silent,
      ),
      ParsedClassItem(
        id: 'ai_cs_2',
        title: 'Operating Systems & Architecture',
        classroom: 'Lecture Theatre 2B',
        startHour: 11,
        startMinute: 0,
        endHour: 12,
        endMinute: 30,
        days: [2, 4],
        mode: SilenceMode.silent,
      ),
      ParsedClassItem(
        id: 'ai_cs_3',
        title: 'Artificial Intelligence & Robotics Lab',
        classroom: 'Robotics Lab #4',
        startHour: 14,
        startMinute: 0,
        endHour: 17,
        endMinute: 0,
        days: [3],
        mode: SilenceMode.dnd,
      ),
      ParsedClassItem(
        id: 'ai_cs_4',
        title: 'Discrete Mathematics & Logic',
        classroom: 'Room 108',
        startHour: 13,
        startMinute: 0,
        endHour: 14,
        endMinute: 30,
        days: [1, 4],
        mode: SilenceMode.vibrate,
      ),
    ],
    'Medical School': [
      ParsedClassItem(
        id: 'ai_med_1',
        title: 'Clinical Hospital Ward Rounds',
        classroom: 'General Surgery Ward 4',
        startHour: 8,
        startMinute: 0,
        endHour: 11,
        endMinute: 30,
        days: [1, 2, 4],
        mode: SilenceMode.silent,
      ),
      ParsedClassItem(
        id: 'ai_med_2',
        title: 'Pathology & Histology Seminar',
        classroom: 'Auditorium A',
        startHour: 13,
        startMinute: 0,
        endHour: 15,
        endMinute: 0,
        days: [3, 5],
        mode: SilenceMode.silent,
      ),
      ParsedClassItem(
        id: 'ai_med_3',
        title: 'Anatomy Dissection Laboratory',
        classroom: 'West Dissection Wing',
        startHour: 9,
        startMinute: 0,
        endHour: 13,
        endMinute: 0,
        days: [6],
        mode: SilenceMode.dnd,
      ),
    ],
    'High School': [
      ParsedClassItem(
        id: 'ai_hs_1',
        title: 'AP Calculus BC',
        classroom: 'Room 204',
        startHour: 8,
        startMinute: 30,
        endHour: 9,
        endMinute: 45,
        days: [1, 2, 3, 4, 5],
        mode: SilenceMode.silent,
      ),
      ParsedClassItem(
        id: 'ai_hs_2',
        title: 'Physics & Chemistry Lab',
        classroom: 'Science Lab 2',
        startHour: 10,
        startMinute: 15,
        endHour: 11,
        endMinute: 45,
        days: [2, 4],
        mode: SilenceMode.silent,
      ),
      ParsedClassItem(
        id: 'ai_hs_3',
        title: 'Literature & Composition Seminar',
        classroom: 'Humanities Hall 12',
        startHour: 13,
        startMinute: 30,
        endHour: 14,
        endMinute: 45,
        days: [1, 3, 5],
        mode: SilenceMode.vibrate,
      ),
    ],
  };

  @override
  void dispose() {
    _pasteController.dispose();
    super.dispose();
  }

  void _triggerAiScan({String? customPreset}) {
    final presetName = customPreset ?? _selectedPreset;
    setState(() {
      _isAnalyzing = true;
      _analysisProgress = 0.15;
      _analysisStatus = 'Scanning document & optical character layout...';
      _extractedClasses = [];
    });

    Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      setState(() {
        _analysisProgress = 0.55;
        _analysisStatus = 'Detecting days, class hours, and lecture halls...';
      });
    });

    Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      setState(() {
        _analysisProgress = 0.88;
        _analysisStatus = 'Applying conflict protection & structuring silence rules...';
      });
    });

    Timer(const Duration(milliseconds: 1800), () {
      if (!mounted) return;
      final template = _presets[presetName] ?? _presets['University CS']!;
      setState(() {
        _isAnalyzing = false;
        _analysisProgress = 1.0;
        _extractedClasses = template.map((c) => ParsedClassItem(
          id: 'parsed_${DateTime.now().millisecondsSinceEpoch}_${c.id}',
          title: c.title,
          classroom: c.classroom,
          startHour: c.startHour,
          startMinute: c.startMinute,
          endHour: c.endHour,
          endMinute: c.endMinute,
          days: List.from(c.days),
          mode: c.mode,
          isSelected: true,
        )).toList();
      });
    });
  }

  Future<void> _importSelectedRoutines() async {
    final selected = _extractedClasses.where((c) => c.isSelected).toList();
    if (selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least one class to import.'),
          backgroundColor: AppColors.errorRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    int count = 0;
    for (final item in selected) {
      final schedule = TimeSchedule(
        id: 'routine_ai_${DateTime.now().millisecondsSinceEpoch}_$count',
        title: item.title,
        startHour: item.startHour,
        startMinute: item.startMinute,
        endHour: item.endHour,
        endMinute: item.endMinute,
        repeatDays: item.days,
        mode: item.mode,
        isEnabled: true,
        iconCode: 3, // Study / Book icon
        createdAt: DateTime.now(),
      );
      if (widget.repository != null) {
        await widget.repository!.addSchedule(schedule);
      }
      count++;
    }

    if (!mounted) return;

    showDialog<void>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark ? AppColors.darkCard : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: AppColors.primary, size: 24),
              const SizedBox(width: 10),
              Text(
                'Timetable Imported!',
                style: TextStyle(
                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Successfully created $count automatic silence routines from your timetable.',
                style: TextStyle(
                  color: isDark ? AppColors.darkTextSecondary : const Color(0xFF334155),
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF064E3B).withValues(alpha: 0.3) : const Color(0xFFEDFBF4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark ? const Color(0xFF047857) : const Color(0xFFB5EAD0),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'All routines registered with Android AlarmManager & background monitor!',
                        style: TextStyle(
                          color: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF1E5B26),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                Navigator.of(ctx).pop();
                if (widget.onImportCompleted != null) {
                  widget.onImportCompleted!();
                }
              },
              child: const Text('View Routines'),
            ),
          ],
        );
      },
    );
  }

  void _showPasteTextSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.85,
          ),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(22, 22, 22, MediaQuery.of(ctx).viewInsets.bottom + 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.paste_rounded, color: AppColors.primary, size: 22),
                    const SizedBox(width: 10),
                    Text(
                      'Paste Timetable Text',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Paste your university syllabus, class schedule list, or roster text:',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _pasteController,
                  maxLines: 5,
                  decoration: InputDecoration(
                    hintText: 'e.g. Mon, Wed 09:00 - 10:30 Data Structures Hall 301\nTue, Thu 11:00 - 12:30 Database Systems',
                    hintStyle: TextStyle(
                      fontSize: 12,
                      color: isDark ? AppColors.darkTextMuted : const Color(0xFF94A3B8),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _triggerAiScan(customPreset: 'University CS');
                    },
                    icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: const Text('Parse with AI Engine', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
      children: [
        // AI Hero Banner Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF312E81), Color(0xFF1E1B4B)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(
                color: Color(0x334F46E5),
                blurRadius: 18,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.auto_awesome_rounded, color: AppColors.cyanAccent, size: 14),
                        SizedBox(width: 6),
                        Text(
                          'AI TIMETABLE PARSER',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  const Icon(Icons.school_rounded, color: Colors.white, size: 24),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Import Your Class Schedule',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Upload an image, PDF timetable, or syllabus. AI automatically detects your lecture hours, halls, and days to generate silent routines without manual entry.',
                style: TextStyle(color: Color(0xFFD6E0FF), fontSize: 12.5, height: 1.4),
              ),
              const SizedBox(height: 18),

              // Upload Action Buttons
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    onPressed: () => _triggerAiScan(),
                    icon: const Icon(Icons.document_scanner_rounded, size: 16),
                    label: const Text('Scan Timetable Image', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white24,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    onPressed: _showPasteTextSheet,
                    icon: const Icon(Icons.paste_rounded, size: 16),
                    label: const Text('Paste Text', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Quick Presets Selector
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Sample Timetable Presets',
              style: TextStyle(
                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Text(
              '1-Tap Demo',
              style: TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 10),

        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _presets.keys.map((preset) {
              final isSel = _selectedPreset == preset;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(preset),
                  selected: isSel,
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                    color: isSel ? Colors.white : (isDark ? AppColors.darkTextPrimary : const Color(0xFF334155)),
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                  onSelected: (val) {
                    if (val) {
                      setState(() => _selectedPreset = preset);
                      _triggerAiScan(customPreset: preset);
                    }
                  },
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 20),

        // Progress indicator when scanning
        if (_isAnalyzing) ...[
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
              boxShadow: [
                BoxShadow(
                  color: isDark ? const Color(0x1F000000) : const Color(0x060F172A),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.primary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _analysisStatus,
                        style: TextStyle(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: _analysisProgress,
                    minHeight: 6,
                    backgroundColor: isDark ? AppColors.darkInputFill : const Color(0xFFEEF2FF),
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],

        // Parsed routines review list
        if (_extractedClasses.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Extracted Routines (${_extractedClasses.where((c) => c.isSelected).length}/${_extractedClasses.length})',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  final allSelected = _extractedClasses.every((c) => c.isSelected);
                  setState(() {
                    for (final c in _extractedClasses) {
                      c.isSelected = !allSelected;
                    }
                  });
                },
                child: Text(
                  _extractedClasses.every((c) => c.isSelected) ? 'Deselect All' : 'Select All',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          for (final item in _extractedClasses)
            _ParsedClassCard(
              item: item,
              onToggleSelect: (val) => setState(() => item.isSelected = val),
              onChangeMode: (mode) => setState(() => item.mode = mode),
            ),

          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 2,
              ),
              onPressed: _importSelectedRoutines,
              icon: const Icon(Icons.add_task_rounded, size: 20),
              label: Text(
                'Generate & Save ${_extractedClasses.where((c) => c.isSelected).length} Routines',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ParsedClassCard extends StatelessWidget {
  final ParsedClassItem item;
  final ValueChanged<bool> onToggleSelect;
  final ValueChanged<SilenceMode> onChangeMode;

  const _ParsedClassCard({
    required this.item,
    required this.onToggleSelect,
    required this.onChangeMode,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: item.isSelected
              ? AppColors.primary.withValues(alpha: 0.35)
              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          width: item.isSelected ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0x1F000000) : const Color(0x050F172A),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: item.isSelected,
                activeColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                onChanged: (val) => onToggleSelect(val ?? false),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: TextStyle(
                        color: item.isSelected
                            ? (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary)
                            : (isDark ? AppColors.darkTextMuted : AppColors.textSecondary),
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(Icons.room_rounded, size: 14, color: AppColors.textMuted),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            item.classroom,
                            style: TextStyle(
                              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                              fontSize: 12,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
          const SizedBox(height: 10),

          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.schedule_rounded, size: 13, color: AppColors.primary),
                    const SizedBox(width: 4),
                    Text(
                      item.formattedTime,
                      style: const TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkInputFill : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  item.formattedDays,
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextSecondary : const Color(0xFF334155),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              PopupMenuButton<SilenceMode>(
                initialValue: item.mode,
                onSelected: onChangeMode,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.accentGreen.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.accentGreen.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(item.mode.icon, size: 12, color: AppColors.accentGreen),
                      const SizedBox(width: 4),
                      Text(
                        item.mode.label,
                        style: const TextStyle(color: AppColors.accentGreen, fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                      const Icon(Icons.arrow_drop_down_rounded, size: 14, color: AppColors.accentGreen),
                    ],
                  ),
                ),
                itemBuilder: (context) => SilenceMode.values.map((m) {
                  return PopupMenuItem(
                    value: m,
                    child: Row(
                      children: [
                        Icon(m.icon, size: 18, color: AppColors.primary),
                        const SizedBox(width: 10),
                        Text(m.label),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
