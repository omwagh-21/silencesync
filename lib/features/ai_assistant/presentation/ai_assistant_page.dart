import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../time_rules/data/schedule_repository.dart';
import '../../rules/data/rule_engine_service.dart';
import '../../location/data/location_repository.dart';
import '../../meetings/data/meeting_repository.dart';
import '../../calls/data/emergency_calls_repository.dart';
import '../../../core/services/sound_scheduler_service.dart';
import 'package:image_picker/image_picker.dart';
import '../../time_rules/domain/models/time_schedule.dart';
import '../data/ai_assistant_service.dart';

class AiAssistantPage extends StatefulWidget {
  final ScheduleRepository scheduleRepo;
  final LocationRepository locationRepo;

  const AiAssistantPage({
    super.key,
    required this.scheduleRepo,
    required this.locationRepo,
  });

  @override
  State<AiAssistantPage> createState() => _AiAssistantPageState();
}

class _AiAssistantPageState extends State<AiAssistantPage> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  late final AiAssistantService _aiService;
  bool _isInitializing = true;

  @override
  void initState() {
    super.initState();
    _aiService = AiAssistantService();
    _initializeAi();
  }

  Future<void> _initializeAi() async {
    await _aiService.initialize(
      scheduleRepo: widget.scheduleRepo,
      ruleEngine: RuleEngineService(),
      locationRepo: widget.locationRepo,
      meetingRepo: MeetingRepository(),
      soundService: SoundSchedulerService(),
      callsRepo: EmergencyCallsRepository(),
    );
    if (mounted) {
      setState(() => _isInitializing = false);
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty || _aiService.isProcessing) return;

    _textController.clear();
    _scrollToBottom();

    await _aiService.sendMessage(text);
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: _aiService,
      builder: (context, _) {
        return Scaffold(
          backgroundColor:
              isDark ? AppColors.darkBackground : AppColors.lightBackground,
          body: SafeArea(
            child: Column(
              children: [
                // ── Header ──
                _buildHeader(isDark),

                // ── Chat Messages ──
                Expanded(
                  child: _aiService.messages.isEmpty
                      ? _buildWelcomeView(isDark)
                      : _buildMessagesList(isDark),
                ),

                // ── Input Bar ──
                _buildInputBar(isDark),
              ],
            ),
          ),
        );
      },
    );
  }

  // ─────────────────────────────────────────────────────────────────────
  // HEADER
  // ─────────────────────────────────────────────────────────────────────

  Widget _buildHeader(bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        border: Border(
          bottom: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 0.5,
          ),
        ),
      ),
      child: Row(
        children: [
          // AI Avatar
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(13),
              boxShadow: [
                BoxShadow(
                  color: AppColors.violetAccent.withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(Icons.auto_awesome_rounded,
                color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),

          // Title + status
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SilentSync AI',
                  style: TextStyle(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 1),
                InkWell(
                  onTap: () => _showModelSelectorModal(context, isDark),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _isInitializing
                                ? AppColors.warningOrange
                                : _aiService.isServerOnline
                                    ? AppColors.accentGreen
                                    : const Color(0xFF06B6D4),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _isInitializing
                              ? 'Connecting...'
                              : _aiService.isServerOnline
                                  ? '${_aiService.currentModelOption.displayName} · Online'
                                  : 'Local AI Engine · Ready',
                          style: TextStyle(
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 14,
                          color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Clear conversation
          if (_aiService.messages.isNotEmpty)
            IconButton(
              tooltip: 'Clear conversation',
              onPressed: () {
                _aiService.clearConversation();
              },
              icon: Icon(
                Icons.delete_sweep_rounded,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.textSecondary,
                size: 22,
              ),
            ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────
  // WELCOME VIEW (Empty State)
  // ─────────────────────────────────────────────────────────────────────

  Widget _buildWelcomeView(bool isDark) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      children: [
        // Hero gradient card
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1D2945), Color(0xFF17213A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.35), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.2),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(Icons.auto_awesome_rounded,
                    color: Colors.white, size: 28),
              ),
              const SizedBox(height: 16),
              const Text(
                'SilentSync AI Assistant',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Powered by Local Open-Source AI · Ask me anything about your sound profiles, schedules, and automations.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Quick action chips
        Text(
          'Try asking',
          style: TextStyle(
            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),

        _QuickActionChip(
          icon: Icons.add_a_photo_rounded,
          label: '📷 Upload / Scan Timetable Image (OCR)',
          color: const Color(0xFF06B6D4),
          onTap: () => _showImageSourcePicker(context, isDark),
        ),
        const SizedBox(height: 8),
        _QuickActionChip(
          icon: Icons.calendar_month_rounded,
          label: '📅 Import College Timetable Text',
          color: const Color(0xFF8B5CF6),
          onTap: () => _showUploadTimetableModal(context, isDark),
        ),
        const SizedBox(height: 8),
        _QuickActionChip(
          icon: Icons.phone_in_talk_rounded,
          label: '📞 Who can call me during silent mode?',
          color: const Color(0xFFE11D48),
          onTap: () => _sendQuickMessage(
              'Who can call me during silent mode? Show my VIP emergency whitelist.'),
        ),
        const SizedBox(height: 8),
        _QuickActionChip(
          icon: Icons.volume_off_rounded,
          label: 'Silence my phone tomorrow 9 AM to 1 PM',
          color: const Color(0xFF6366F1),
          onTap: () => _sendQuickMessage(
              'Silence my phone tomorrow from 9 AM to 1 PM'),
        ),
        const SizedBox(height: 8),
        _QuickActionChip(
          icon: Icons.rule_rounded,
          label: 'What rules are currently active?',
          color: const Color(0xFF0D9488),
          onTap: () =>
              _sendQuickMessage('What rules are currently active?'),
        ),
        const SizedBox(height: 8),
        _QuickActionChip(
          icon: Icons.help_outline_rounded,
          label: 'Why is my phone still silent?',
          color: const Color(0xFFE11D48),
          onTap: () =>
              _sendQuickMessage('Why is my phone still silent?'),
        ),
        const SizedBox(height: 8),
        _QuickActionChip(
          icon: Icons.schedule_rounded,
          label: 'Keep my phone silent every weekday during college hours',
          color: const Color(0xFF7C3AED),
          onTap: () => _sendQuickMessage(
              'Keep my phone silent every weekday during college hours from 9 AM to 4 PM'),
        ),
        const SizedBox(height: 8),
        _QuickActionChip(
          icon: Icons.security_rounded,
          label: 'Check my Android permissions',
          color: const Color(0xFFF59E0B),
          onTap: () =>
              _sendQuickMessage('Check my Android permissions status'),
        ),
        const SizedBox(height: 8),
        _QuickActionChip(
          icon: Icons.place_rounded,
          label: 'Show my saved location zones',
          color: const Color(0xFF10B981),
          onTap: () =>
              _sendQuickMessage('Show me my saved location geofence zones'),
        ),
        const SizedBox(height: 8),
        _QuickActionChip(
          icon: Icons.my_location_rounded,
          label: 'Where am I? Check GPS accuracy',
          color: const Color(0xFF0284C7),
          onTap: () =>
              _sendQuickMessage('Where am I? Check my GPS accuracy'),
        ),
      ],
    );
  }

  void _sendQuickMessage(String text) {
    _textController.text = text;
    _sendMessage();
  }

  void _showUploadTimetableModal(BuildContext context, bool isDark) {
    final timetableCtrl = TextEditingController(
      text: 'Monday: Data Structures 09:00 - 10:30, Discrete Math 13:00 - 14:30\n'
          'Tuesday: Operating Systems 11:00 - 12:30\n'
          'Wednesday: AI & Robotics Lab 14:00 - 17:00\n'
          'Thursday: Operating Systems 11:00 - 12:30\n'
          'Friday: Data Structures 09:00 - 10:30',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return Container(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
              ),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white24 : Colors.black12,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.calendar_month_rounded, color: Colors.white, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'AI Timetable Scheduler',
                                style: TextStyle(
                                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'Paste your classes or choose a preset to auto-mute phone',
                                style: TextStyle(
                                  color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Photo Upload Option Card
                    InkWell(
                      onTap: () {
                        Navigator.of(modalCtx).pop();
                        _showImageSourcePicker(context, isDark);
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isDark
                                ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                                : [const Color(0xFFEFF6FF), const Color(0xFFF1F5F9)],
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.violetAccent.withValues(alpha: 0.4),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppColors.violetAccent.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.add_a_photo_rounded, color: AppColors.violetAccent, size: 18),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Scan Timetable Photo / Image',
                                    style: TextStyle(
                                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'Use camera or gallery for automatic OCR parsing',
                                    style: TextStyle(
                                      color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.arrow_forward_ios_rounded, size: 13, color: AppColors.violetAccent),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Preset Chips
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ActionChip(
                          avatar: const Icon(Icons.school_rounded, size: 16),
                          label: const Text('🎓 University CS', style: TextStyle(fontSize: 12)),
                          onPressed: () {
                            setModalState(() {
                              timetableCtrl.text =
                                  'Monday: Data Structures 09:00 - 10:30, Discrete Math 13:00 - 14:30\n'
                                  'Tuesday: Operating Systems 11:00 - 12:30\n'
                                  'Wednesday: AI & Robotics Lab 14:00 - 17:00\n'
                                  'Thursday: Operating Systems 11:00 - 12:30\n'
                                  'Friday: Data Structures 09:00 - 10:30';
                            });
                          },
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.local_hospital_rounded, size: 16),
                          label: const Text('🏥 Medical School', style: TextStyle(fontSize: 12)),
                          onPressed: () {
                            setModalState(() {
                              timetableCtrl.text =
                                  'Monday: Clinical Ward Rounds 08:00 - 11:30\n'
                                  'Wednesday: Pathology Seminar 13:00 - 15:00\n'
                                  'Saturday: Anatomy Dissection 09:00 - 13:00';
                            });
                          },
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.engineering_rounded, size: 16),
                          label: const Text('📐 Engineering 9-4', style: TextStyle(fontSize: 12)),
                          onPressed: () {
                            setModalState(() {
                              timetableCtrl.text =
                                  'Monday to Friday: Engineering Classes 09:00 - 16:00';
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Multiline Text Field
                    TextField(
                      controller: timetableCtrl,
                      maxLines: 6,
                      minLines: 3,
                      style: TextStyle(
                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                        fontSize: 13.5,
                      ),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: isDark ? AppColors.darkInputFill : const Color(0xFFF8FAFC),
                        hintText: 'Paste timetable or syllabus here...',
                        hintStyle: TextStyle(
                          color: isDark ? AppColors.darkTextMuted : AppColors.textMuted,
                          fontSize: 13,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Action Button
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.violetAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () {
                        final text = timetableCtrl.text.trim();
                        if (text.isNotEmpty) {
                          Navigator.of(modalCtx).pop();
                          _sendQuickMessage(
                            'Please schedule this college timetable into silence routines:\n\n$text',
                          );
                        }
                      },
                      icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                      label: const Text(
                        'Auto-Schedule with AI',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showImageSourcePicker(BuildContext context, bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Container(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + MediaQuery.of(sheetCtx).viewPadding.bottom),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF06B6D4), Color(0xFF3B82F6)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.document_scanner_rounded, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Upload Timetable Image',
                          style: TextStyle(
                            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Scan syllabus, schedule photo, or screenshot with AI OCR',
                          style: TextStyle(
                            color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                tileColor: isDark ? AppColors.darkInputFill : const Color(0xFFF8FAFC),
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.camera_alt_rounded, color: Color(0xFF8B5CF6), size: 20),
                ),
                title: Text(
                  'Take Photo with Camera',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  'Capture paper timetable or classroom board',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _pickAndAnalyzeImage(ImageSource.camera, isDark);
                },
              ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                tileColor: isDark ? AppColors.darkInputFill : const Color(0xFFF8FAFC),
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFF06B6D4).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.photo_library_rounded, color: Color(0xFF06B6D4), size: 20),
                ),
                title: Text(
                  'Choose from Gallery / Screenshots',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  'Select screenshot or downloaded timetable graphic',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _pickAndAnalyzeImage(ImageSource.gallery, isDark);
                },
              ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                tileColor: isDark ? AppColors.darkInputFill : const Color(0xFFF8FAFC),
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.edit_note_rounded, color: Color(0xFF10B981), size: 22),
                ),
                title: Text(
                  'Paste Timetable Text',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  'Type or paste text directly without an image',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _showUploadTimetableModal(context, isDark);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickAndAnalyzeImage(ImageSource source, bool isDark) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, imageQuality: 90);
      if (picked == null || !mounted) return;

      // Show loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (dialogCtx) => Dialog(
          backgroundColor: isDark ? AppColors.darkCard : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 44,
                  height: 44,
                  child: CircularProgressIndicator(
                    strokeWidth: 3.5,
                    valueColor: AlwaysStoppedAnimation<Color>(AppColors.violetAccent),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Analyzing Timetable Image',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Preprocessing image, running OCR, and extracting schedule routines...',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      final bytes = await picked.readAsBytes();
      final result = await _aiService.uploadAndAnalyzeTimetable(
        bytes: bytes,
        filename: picked.name,
      );

      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop(); // dismiss loading dialog

      final schedules = (result['schedules'] as List?) ?? [];
      if (schedules.isEmpty) {
        final raw = result['rawText']?.toString() ?? '';
        showDialog(
          context: context,
          builder: (alertCtx) => AlertDialog(
            backgroundColor: isDark ? AppColors.darkCard : Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Text('No Clear Routines Found'),
            content: Text(
              raw.isNotEmpty
                  ? 'OCR Text detected:\n"$raw"\n\nCould not extract definite times. You can paste and adjust it directly in the text scheduler.'
                  : 'Could not read text from this image. Please ensure the timetable is well-lit and legible.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(alertCtx).pop(),
                child: const Text('Close'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.of(alertCtx).pop();
                  _showUploadTimetableModal(context, isDark);
                },
                child: const Text('Open Text Scheduler'),
              ),
            ],
          ),
        );
        return;
      }

      _showParsedSchedulesPreviewSheet(result, isDark);
    } catch (e) {
      if (!mounted) return;
      // Close dialog if still open
      Navigator.of(context, rootNavigator: true).pop();

      showDialog(
        context: context,
        builder: (errCtx) => AlertDialog(
          backgroundColor: isDark ? AppColors.darkCard : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(
            children: const [
              Icon(Icons.info_outline_rounded, color: AppColors.violetAccent, size: 24),
              SizedBox(width: 10),
              Text('Python Server Offline', style: TextStyle(fontSize: 17)),
            ],
          ),
          content: Text(
            'Timetable image OCR and vision analysis requires the free local Python AI backend.\n\n'
            'To enable image scanning:\n'
            '1. Start the server on your PC:\n'
            '   python -m python_ai.main\n\n'
            '2. In the meantime, you can schedule your timetable instantly using text presets or by typing your class hours.',
            style: TextStyle(
              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              fontSize: 13.5,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(errCtx).pop(),
              child: const Text('Dismiss'),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.edit_note_rounded, size: 18),
              label: const Text('Paste Timetable Text'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.violetAccent),
              onPressed: () {
                Navigator.of(errCtx).pop();
                _showUploadTimetableModal(context, isDark);
              },
            ),
          ],
        ),
      );
    }
  }

  void _showParsedSchedulesPreviewSheet(Map<String, dynamic> data, bool isDark) {
    final rawList = (data['schedules'] as List?) ?? [];
    final schedules = rawList.map((e) => Map<String, dynamic>.from(e as Map)).toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetCtx).size.height * 0.85,
          ),
          padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + MediaQuery.of(sheetCtx).viewPadding.bottom),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.check_circle_outline_rounded, color: Color(0xFF10B981), size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Timetable OCR Extracted',
                          style: TextStyle(
                            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Found ${schedules.length} class routines ready to schedule',
                          style: TextStyle(
                            color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: schedules.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = schedules[index];
                    final title = item['title']?.toString() ?? 'Class Routine';
                    final sH = (item['startHour'] as num?)?.toInt() ?? 0;
                    final sM = (item['startMinute'] as num?)?.toInt() ?? 0;
                    final eH = (item['endHour'] as num?)?.toInt() ?? 0;
                    final eM = (item['endMinute'] as num?)?.toInt() ?? 0;
                    final timeStr =
                        '${sH.toString().padLeft(2, '0')}:${sM.toString().padLeft(2, '0')} - ${eH.toString().padLeft(2, '0')}:${eM.toString().padLeft(2, '0')}';
                    final modeStr = item['mode']?.toString() ?? 'SILENT';

                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkInputFill : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                          width: 0.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: AppColors.violetAccent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.school_rounded, color: AppColors.violetAccent, size: 18),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: TextStyle(
                                    color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$timeStr · Weekdays · $modeStr',
                                  style: TextStyle(
                                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.violetAccent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () async {
                  Navigator.of(sheetCtx).pop();

                  for (int i = 0; i < schedules.length; i++) {
                    final item = schedules[i];
                    final title = item['title']?.toString() ?? 'Class Routine';
                    final sH = (item['startHour'] as num?)?.toInt() ?? 9;
                    final sM = (item['startMinute'] as num?)?.toInt() ?? 0;
                    final eH = (item['endHour'] as num?)?.toInt() ?? 10;
                    final eM = (item['endMinute'] as num?)?.toInt() ?? 0;
                    final repeatDays = (item['repeatDays'] as List?)
                            ?.map((e) => (e as num).toInt())
                            .toList() ??
                        [1, 2, 3, 4, 5];

                    final schedule = TimeSchedule(
                      id: 'routine_${DateTime.now().millisecondsSinceEpoch}_$i',
                      title: title,
                      startHour: sH,
                      startMinute: sM,
                      endHour: eH,
                      endMinute: eM,
                      repeatDays: repeatDays,
                      mode: SilenceMode.fromCode(item['mode']?.toString()),
                      isEnabled: true,
                      iconCode: 0,
                      createdAt: DateTime.now(),
                    );

                    await widget.scheduleRepo.addSchedule(schedule);
                  }

                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('✅ Added ${schedules.length} routines to SilentSync!'),
                        backgroundColor: const Color(0xFF10B981),
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    );
                  }

                  await _aiService.sendMessage('I just imported ${schedules.length} routine(s) from my timetable image.');
                },
                icon: const Icon(Icons.add_task_rounded, size: 20),
                label: Text(
                  'Add All ${schedules.length} Routines to SilentSync',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showModelSelectorModal(BuildContext context, bool isDark) {
    final urlController = TextEditingController(text: _aiService.backendUrl);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) {
        return StatefulBuilder(
          builder: (bottomSheetCtx, setModalState) {
            return Container(
              padding: EdgeInsets.fromLTRB(
                24,
                20,
                24,
                32 + MediaQuery.of(bottomSheetCtx).viewInsets.bottom,
              ),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 20,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white24 : Colors.black12,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.psychology_rounded, color: Colors.white, size: 24),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Python AI Backend & Models',
                                style: TextStyle(
                                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '100% Free & Open-Source · FastAPI + Ollama Llama 3.2',
                                style: TextStyle(
                                  color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Python Server URL Box
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkInputFill : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.dns_rounded, size: 16, color: AppColors.violetAccent),
                              const SizedBox(width: 6),
                              Text(
                                'Python Backend URL',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                _aiService.isAvailable ? '🟢 Online' : '🔴 Offline',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: _aiService.isAvailable ? AppColors.accentGreen : AppColors.errorRed,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: urlController,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                  ),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    hintText: 'e.g. http://10.0.2.2:8000',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.violetAccent,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                onPressed: () async {
                                  await _aiService.setBackendUrl(urlController.text);
                                  setModalState(() {});
                                },
                                child: const Text('Save & Test', style: TextStyle(fontSize: 12)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '• Android Emulator: http://10.0.2.2:8000\n'
                            '• Physical Phone on Wi-Fi: http://<Your-PC-IP>:8000\n'
                            '• Windows: http://localhost:8000',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: isDark ? AppColors.darkTextMuted : AppColors.textMuted,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    Text(
                      'Select AI Inference Engine',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),

                    ...kAvailableFreeAiModels.map((option) {
                      final isSelected = _aiService.selectedModelId == option.id;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? (isDark ? const Color(0xFF312E81) : const Color(0xFFEEF2FF))
                              : (isDark ? AppColors.darkInputFill : const Color(0xFFF8FAFC)),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.violetAccent
                                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () async {
                            Navigator.of(modalCtx).pop();
                            await _aiService.setModel(option.id);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Switched to ${option.displayName}'),
                                  backgroundColor: AppColors.violetAccent,
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                              );
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Icon(
                                  isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                  color: isSelected ? AppColors.violetAccent : (isDark ? Colors.white38 : Colors.black26),
                                  size: 22,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            option.displayName,
                                            style: TextStyle(
                                              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: isSelected
                                                  ? AppColors.violetAccent.withValues(alpha: 0.2)
                                                  : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              option.badge,
                                              style: TextStyle(
                                                color: isSelected ? AppColors.violetAccent : (isDark ? Colors.white70 : Colors.black54),
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        option.description,
                                        style: TextStyle(
                                          color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                          fontSize: 12,
                                          height: 1.3,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ─────────────────────────────────────────────────────────────────────
  // MESSAGES LIST
  // ─────────────────────────────────────────────────────────────────────

  Widget _buildMessagesList(bool isDark) {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      itemCount: _aiService.messages.length,
      itemBuilder: (context, index) {
        final msg = _aiService.messages[index];
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          builder: (context, value, child) => Opacity(
            opacity: value,
            child: Transform.translate(
              offset: Offset(0, 8 * (1 - value)),
              child: child,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: msg.isLoading
                ? _buildLoadingBubble(isDark)
                : _MessageBubble(
                  message: msg,
                  isDark: isDark,
                  onRetry: msg.isError ? () => _aiService.retryLastMessage() : null,
                  onConfirm: msg.confirmationRequired ? () => _aiService.confirmPendingAction(msg) : null,
                  onCancel: msg.confirmationRequired ? () => _aiService.cancelPendingAction() : null,
                  onCopy: () {
                    Clipboard.setData(ClipboardData(text: msg.text));
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Copied to clipboard'),
                          duration: const Duration(seconds: 1),
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      );
                    }
                  },
                  ),
          ),
        );
      },
    );
  }

  Widget _buildLoadingBubble(bool isDark) {
    return _TypingIndicatorBubble(isDark: isDark);
  }

  // ─────────────────────────────────────────────────────────────────────
  // INPUT BAR
  // ─────────────────────────────────────────────────────────────────────

  Widget _buildInputBar(bool isDark) {
    final canSend = !_aiService.isProcessing && !_isInitializing;

    return Container(
      padding: EdgeInsets.fromLTRB(
          12, 8, 8, 8 + MediaQuery.of(context).viewPadding.bottom),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 0.5,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0x30000000) : const Color(0x08000000),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Image / Photo Upload Button
          Container(
            width: 40,
            height: 40,
            margin: const EdgeInsets.only(bottom: 2, right: 6),
            child: Material(
              color: isDark ? AppColors.darkInputFill : const Color(0xFFF1F5F9),
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: 'Upload / Scan Timetable Image',
                icon: const Icon(
                  Icons.add_photo_alternate_rounded,
                  color: AppColors.violetAccent,
                  size: 20,
                ),
                onPressed: () => _showImageSourcePicker(context, isDark),
              ),
            ),
          ),
          // Timetable Presets Button
          Container(
            width: 40,
            height: 40,
            margin: const EdgeInsets.only(bottom: 2, right: 6),
            child: Material(
              color: isDark ? AppColors.darkInputFill : const Color(0xFFF1F5F9),
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: 'Timetable Text & Presets',
                icon: const Icon(
                  Icons.calendar_month_rounded,
                  color: AppColors.violetAccent,
                  size: 20,
                ),
                onPressed: () => _showUploadTimetableModal(context, isDark),
              ),
            ),
          ),
          Expanded(
            child: Container(
              constraints: const BoxConstraints(maxHeight: 120),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkInputFill : AppColors.lightInputFill,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: isDark
                      ? AppColors.darkBorder
                      : AppColors.lightBorder,
                  width: 0.5,
                ),
              ),
              child: TextField(
                controller: _textController,
                focusNode: _focusNode,
                maxLines: 4,
                minLines: 1,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.newline,
                style: TextStyle(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.textPrimary,
                  fontSize: 15,
                ),
                decoration: InputDecoration(
                  hintText: _isInitializing
                      ? 'Starting SilentSync AI...'
                      : 'Ask SilentSync AI...',
                  hintStyle: TextStyle(
                    color: isDark
                        ? AppColors.darkTextMuted
                        : AppColors.textMuted,
                    fontSize: 14.5,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 10),
                ),
                onSubmitted: canSend ? (_) => _sendMessage() : null,
              ),
            ),
          ),
          const SizedBox(width: 6),
          // Send button
          Container(
            width: 44,
            height: 44,
            margin: const EdgeInsets.only(bottom: 2),
            child: Material(
              color: canSend
                  ? AppColors.violetAccent
                  : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
              borderRadius: BorderRadius.circular(22),
              child: InkWell(
                onTap: canSend ? _sendMessage : null,
                borderRadius: BorderRadius.circular(22),
                child: Icon(
                  Icons.arrow_upward_rounded,
                  color: canSend
                      ? Colors.white
                      : (isDark
                          ? AppColors.darkTextMuted
                          : AppColors.textMuted),
                  size: 22,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// MESSAGE BUBBLE
// ─────────────────────────────────────────────────────────────────────────────

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isDark;
  final VoidCallback? onRetry;
  final VoidCallback? onCopy;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;

  const _MessageBubble({
    required this.message,
    required this.isDark,
    this.onRetry,
    this.onCopy,
    this.onConfirm,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment:
            isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.78,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isUser
                  ? AppColors.violetAccent
                  : message.isError
                      ? (isDark
                          ? const Color(0xFF2D1A1A)
                          : const Color(0xFFFEF2F2))
                      : (isDark ? AppColors.darkCard : Colors.white),
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(20),
                topRight: const Radius.circular(20),
                bottomLeft: Radius.circular(isUser ? 20 : 6),
                bottomRight: Radius.circular(isUser ? 6 : 20),
              ),
              border: isUser
                  ? null
                  : Border.all(
                      color: message.isError
                          ? AppColors.errorRed.withValues(alpha: 0.3)
                          : (isDark
                              ? AppColors.darkBorder
                              : AppColors.lightBorder),
                    ),
              boxShadow: [
                BoxShadow(
                  color: isUser
                      ? AppColors.violetAccent.withValues(alpha: 0.25)
                      : (isDark
                          ? const Color(0x15000000)
                          : const Color(0x08000000)),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: SelectableText(
              message.text,
              style: TextStyle(
                color: isUser
                    ? Colors.white
                    : message.isError
                        ? (isDark
                            ? const Color(0xFFFF8A80)
                            : AppColors.errorRed)
                        : (isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.textPrimary),
                fontSize: 14.5,
                height: 1.45,
              ),
            ),
          ),

          // Action buttons for confirmation
          if (message.confirmationRequired && onConfirm != null)
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.check_circle_rounded, size: 16),
                    label: const Text('Confirm', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    onPressed: onConfirm,
                  ),
                  const SizedBox(width: 8),
                  if (onCancel != null)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.errorRed,
                        side: BorderSide(color: AppColors.errorRed.withValues(alpha: 0.5)),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.close_rounded, size: 16),
                      label: const Text('Cancel', style: TextStyle(fontSize: 13)),
                      onPressed: onCancel,
                    ),
                ],
              ),
            ),

          // Action row for AI messages
          if (!isUser)
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onRetry != null)
                    _MiniActionButton(
                      icon: Icons.refresh_rounded,
                      label: 'Retry',
                      color: AppColors.errorRed,
                      onTap: onRetry!,
                    ),
                  if (onCopy != null && !message.isError)
                    _MiniActionButton(
                      icon: Icons.copy_rounded,
                      label: 'Copy',
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.textMuted,
                      onTap: onCopy!,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// QUICK ACTION CHIP
// ─────────────────────────────────────────────────────────────────────────────

class _QuickActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: isDark ? AppColors.darkCard : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: isDark ? 0.2 : 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 17),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// MINI ACTION BUTTON (Copy / Retry under messages)
// ─────────────────────────────────────────────────────────────────────────────

class _MiniActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _MiniActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TypingIndicatorBubble extends StatefulWidget {
  final bool isDark;

  const _TypingIndicatorBubble({required this.isDark});

  @override
  State<_TypingIndicatorBubble> createState() => _TypingIndicatorBubbleState();
}

class _TypingIndicatorBubbleState extends State<_TypingIndicatorBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: widget.isDark ? AppColors.darkCard : Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomRight: Radius.circular(20),
            bottomLeft: Radius.circular(6),
          ),
          border: Border.all(
            color: widget.isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        child: AnimatedBuilder(
          animation: _animController,
          builder: (context, child) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(3, (i) {
                final delay = i * 0.2;
                final t = ((_animController.value + delay) % 1.0);
                final opacity = 0.3 + 0.7 * (0.5 + 0.5 * _sin(t * 3.14159 * 2));
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Opacity(
                    opacity: opacity.clamp(0.2, 1.0),
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.violetAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                );
              }),
            );
          },
        ),
      ),
    );
  }

  double _sin(double x) {
    x = x % (3.14159 * 2);
    if (x > 3.14159) x -= 3.14159 * 2;
    return x - (x * x * x) / 6 + (x * x * x * x * x) / 120;
  }
}
