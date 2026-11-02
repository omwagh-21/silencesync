import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart' hide Path;
import '../../../core/services/permission_guard.dart';
import '../../../core/theme/app_colors.dart';
import '../../time_rules/domain/models/time_schedule.dart';
import '../data/location_repository.dart';

class GeofencesPage extends StatefulWidget {
  final bool isActiveTab;
  const GeofencesPage({super.key, this.isActiveTab = true});

  @override
  State<GeofencesPage> createState() => _GeofencesPageState();
}

class _GeofencesPageState extends State<GeofencesPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final LocationRepository _locationRepo;
  late final AnimationController _radarController;
  int _selectedMapMode = 0; // 0: Stylized Radar, 1: Satellite Dark, 2: City Grid
  double _mapZoom = 1.0;
  String? _selectedLocationId;
  bool _isPromptShowing = false;
  bool _hasCheckedThisSession = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _locationRepo = LocationRepository()..initialize();
    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    final isTest = WidgetsBinding.instance.runtimeType.toString().toLowerCase().contains('test');
    if (!isTest) {
      _radarController.repeat();
      if (widget.isActiveTab) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _checkPermissionsAndPrompt(isOpening: true);
        });
      }
    } else {
      _radarController.value = 0.5;
    }
  }

  @override
  void didUpdateWidget(GeofencesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActiveTab && !oldWidget.isActiveTab) {
      _hasCheckedThisSession = false;
      final isTest = WidgetsBinding.instance.runtimeType.toString().toLowerCase().contains('test');
      if (!isTest) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _checkPermissionsAndPrompt(isOpening: true);
        });
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.isActiveTab) {
      final isTest = WidgetsBinding.instance.runtimeType.toString().toLowerCase().contains('test');
      if (!isTest) {
        _checkPermissionsAndPrompt(fromResume: true);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _radarController.dispose();
    super.dispose();
  }

  Future<void> _checkPermissionsAndPrompt({
    bool isOpening = false,
    bool fromResume = false,
  }) async {
    if (_isPromptShowing) return;
    if (isOpening && _hasCheckedThisSession) return;
    if (isOpening) _hasCheckedThisSession = true;

    await _locationRepo.checkPermissionsAndServices();
    if (!mounted) return;

    // 1. If location permission is missing, ask for permission first!
    if (!_locationRepo.hasLocationPermission) {
      await _showPermissionRequestSheet();
      return;
    }

    // 2. If location permission is granted, but device location/GPS is turned off, tell user to turn it on!
    if (!_locationRepo.isLocationServiceEnabled) {
      await _showGpsTurnedOffDialog();
      return;
    }

    // 3. Both are ready, refresh live GPS location
    _locationRepo.refreshCurrentLocation();
    if (fromResume && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
              SizedBox(width: 8),
              Text('Location active! Geofences are live.'),
            ],
          ),
          backgroundColor: AppColors.accentGreen,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  Future<void> _showPermissionRequestSheet() async {
    if (_isPromptShowing) return;
    _isPromptShowing = true;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    try {
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.90,
          ),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkBorder : const Color(0xFFD1D5DB),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.location_on_rounded, color: AppColors.primary, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'STEP 1: LOCATION PERMISSION REQUIRED',
                            style: TextStyle(color: Color(0xFFD97706), fontSize: 9.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Location Permission Needed',
                          style: TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w700,
                            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'SilenceSync needs Location permission to automatically silence your phone whenever you arrive at your registered places (Office, College, Library, or Home).',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: isDark ? AppColors.darkTextSecondary : const Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 16),
              _benefitRow(
                icon: Icons.notifications_off_rounded,
                title: 'Automatic Silence on Arrival',
                subtitle: 'Quiet your phone as soon as you step inside the boundary.',
                isDark: isDark,
              ),
              const SizedBox(height: 10),
              _benefitRow(
                icon: Icons.restore_rounded,
                title: 'Auto-Restore When You Leave',
                subtitle: 'Normal ringtone is restored automatically when exiting.',
                isDark: isDark,
              ),
              const SizedBox(height: 10),
              _benefitRow(
                icon: Icons.security_rounded,
                title: '100% Private & Local',
                subtitle: 'Your GPS location is processed purely on-device and never uploaded.',
                isDark: isDark,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  await _locationRepo.requestDeviceLocationPermission();
                  if (!mounted) return;
                  await _locationRepo.checkPermissionsAndServices();
                  if (!mounted) return;

                  // If permission was granted, check if location (GPS) is turned off:
                  if (_locationRepo.hasLocationPermission) {
                    if (!_locationRepo.isLocationServiceEnabled) {
                      _showGpsTurnedOffDialog();
                    } else {
                      _locationRepo.refreshCurrentLocation();
                    }
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text('Location permission is needed for geofencing.'),
                        action: SnackBarAction(
                          label: 'Settings',
                          textColor: Colors.amber,
                          onPressed: () => _locationRepo.openLocationSettings(),
                        ),
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.check_circle_rounded, size: 20),
                label: const Text('Grant Location Permission', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Not Now', style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      ),
    );
    } finally {
      _isPromptShowing = false;
    }
  }

  Future<void> _showGpsTurnedOffDialog() async {
    if (_isPromptShowing) return;
    _isPromptShowing = true;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    try {
      await showDialog(
        context: context,
        barrierDismissible: true,
        builder: (ctx) => AlertDialog(
          backgroundColor: isDark ? AppColors.darkCard : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          contentPadding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.location_off_rounded, color: Color(0xFFEF4444), size: 26),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'LOCATION IS TURNED OFF',
                            style: TextStyle(color: Color(0xFFDC2626), fontSize: 9.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Turn On Device Location',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Your mobile device\'s Location (GPS) is currently turned off.\n\nPlease turn on Location in settings so SilenceSync can detect your quiet zone boundaries and silence your phone.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: isDark ? AppColors.darkTextSecondary : const Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF4285F4),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  await _locationRepo.openLocationSettings();
                },
                icon: const Icon(Icons.settings_rounded, size: 18),
                label: const Text('Turn On Location in Settings', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Dismiss', style: TextStyle(color: AppColors.textMuted)),
              ),
            ],
          ),
        ),
      );
    } finally {
      _isPromptShowing = false;
    }
  }

  Widget _benefitRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isDark,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 2),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: AppColors.primary, size: 16),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }


  void _showAddGeofenceSheet({
    double? initialLat,
    double? initialLon,
    String? initialName,
    String? initialAddress,
  }) {
    final nameController = TextEditingController(text: initialName ?? '');
    final addressController = TextEditingController(text: initialAddress ?? '');
    double selectedRadius = 150.0;
    SilenceMode selectedMode = SilenceMode.silent;
    double targetLat = initialLat ?? _locationRepo.deviceLatitude;
    double targetLon = initialLon ?? _locationRepo.deviceLongitude;
    final latController = TextEditingController(text: targetLat.toStringAsFixed(5));
    final lonController = TextEditingController(text: targetLon.toStringAsFixed(5));
    bool isFetchingGps = false;
    bool showCustomCoords = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;

          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.88,
            ),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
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
                        color: isDark ? AppColors.darkBorder : const Color(0xFFD1D5DB),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.add_location_alt_rounded, color: AppColors.primary, size: 22),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Add Geofence Quiet Zone',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'Select any location & automatically silence phone when entering',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Location Selection Action Buttons: Pick on Real Map, Device GPS, Custom Coordinates
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () async {
                          if (!_locationRepo.hasLocationPermission) {
                            _showPermissionRequestSheet();
                            return;
                          }
                          if (!_locationRepo.isLocationServiceEnabled) {
                            _showGpsTurnedOffDialog();
                            return;
                          }
                          final result = await showDialog<Map<String, dynamic>>(
                            context: ctx,
                            builder: (_) => _MapLocationPickerDialog(
                              initialLat: targetLat,
                              initialLon: targetLon,
                              existingLocations: _locationRepo.locations,
                            ),
                          );
                          if (result != null) {
                            setSheetState(() {
                              targetLat = result['latitude'] as double;
                              targetLon = result['longitude'] as double;
                              latController.text = targetLat.toStringAsFixed(5);
                              lonController.text = targetLon.toStringAsFixed(5);
                              if (result['name'] != null) {
                                nameController.text = result['name'] as String;
                              }
                              if (result['address'] != null) {
                                addressController.text = result['address'] as String;
                              }
                            });
                          }
                        },
                        icon: const Icon(Icons.map_rounded, size: 16),
                        label: const Text(
                          '🗺️ Select on Google Map',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5),
                        ),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: BorderSide(color: AppColors.primary.withValues(alpha: 0.6), width: 1.2),
                          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          backgroundColor: AppColors.primary.withValues(alpha: 0.05),
                        ),
                        onPressed: isFetchingGps
                            ? null
                            : () async {
                                if (!_locationRepo.hasLocationPermission) {
                                  _showPermissionRequestSheet();
                                  return;
                                }
                                if (!_locationRepo.isLocationServiceEnabled) {
                                  _showGpsTurnedOffDialog();
                                  return;
                                }
                                setSheetState(() => isFetchingGps = true);
                                final loc = await _locationRepo.refreshCurrentLocation();
                                setSheetState(() {
                                  isFetchingGps = false;
                                  if (loc != null) {
                                    targetLat = loc['latitude'] ?? targetLat;
                                    targetLon = loc['longitude'] ?? targetLon;
                                    latController.text = targetLat.toStringAsFixed(5);
                                    lonController.text = targetLon.toStringAsFixed(5);
                                    addressController.text =
                                        'Device GPS (${targetLat.toStringAsFixed(5)}, ${targetLon.toStringAsFixed(5)})';
                                  }
                                });
                              },
                        icon: isFetchingGps
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                              )
                            : const Icon(Icons.my_location_rounded, size: 16),
                        label: Text(
                          isFetchingGps ? 'Querying...' : 'Current GPS',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5),
                        ),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: showCustomCoords ? AppColors.accentGreen : const Color(0xFF64748B),
                          side: BorderSide(
                            color: (showCustomCoords ? AppColors.accentGreen : const Color(0xFF64748B))
                                .withValues(alpha: 0.6),
                            width: 1.2,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          backgroundColor: (showCustomCoords ? AppColors.accentGreen : const Color(0xFF64748B))
                              .withValues(alpha: 0.05),
                        ),
                        onPressed: () {
                          setSheetState(() => showCustomCoords = !showCustomCoords);
                        },
                        icon: const Icon(Icons.edit_location_alt_rounded, size: 16),
                        label: Text(
                          showCustomCoords ? 'Hide Lat/Lon' : 'Custom Lat/Lon',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Custom Coordinates Editor (Allows user to select ANY coordinates worldwide)
                  if (showCustomCoords) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkInputFill : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.pin_drop_rounded, size: 15, color: AppColors.primary),
                              const SizedBox(width: 6),
                              const Text(
                                'Enter Any Global Coordinates',
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                              ),
                              const Spacer(),
                              Text(
                                'Global GPS',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: isDark ? AppColors.darkTextSecondary : const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: latController,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                                  decoration: const InputDecoration(
                                    labelText: 'Latitude',
                                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                    isDense: true,
                                  ),
                                  onChanged: (val) {
                                    final parsed = double.tryParse(val);
                                    if (parsed != null) {
                                      targetLat = parsed;
                                      setSheetState(() {});
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: lonController,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                                  decoration: const InputDecoration(
                                    labelText: 'Longitude',
                                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                    isDense: true,
                                  ),
                                  onChanged: (val) {
                                    final parsed = double.tryParse(val);
                                    if (parsed != null) {
                                      targetLon = parsed;
                                      setSheetState(() {});
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],

                  // Selected Coordinates Status Card
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkInputFill : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.gps_fixed_rounded, size: 15, color: AppColors.accentGreen),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Target GPS: ${targetLat.toStringAsFixed(5)}, ${targetLon.toStringAsFixed(5)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: isDark ? AppColors.darkTextPrimary : const Color(0xFF1E293B),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.accentGreen.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'SELECTED',
                            style: TextStyle(color: AppColors.accentGreen, fontSize: 9.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Location Name',
                      hintText: 'Enter name (e.g., Campus, Office, Home)',
                      prefixIcon: Icon(Icons.pin_drop_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: addressController,
                    decoration: const InputDecoration(
                      labelText: 'Address or GPS Landmark',
                      hintText: 'Enter address or description',
                      prefixIcon: Icon(Icons.place_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Radius Selector
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'Geofence Radius',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${selectedRadius.toInt()} meters',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: selectedRadius,
                    min: 50,
                    max: 600,
                    divisions: 11,
                    activeColor: AppColors.primary,
                    inactiveColor: AppColors.primary.withValues(alpha: 0.2),
                    onChanged: (val) => setSheetState(() => selectedRadius = val),
                  ),
                  const SizedBox(height: 10),

                  // Silence Mode when entering zone
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sound profile when mobile enters zone:',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDark ? AppColors.darkTextSecondary : const Color(0xFF334155),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<SilenceMode>(
                          segments: const [
                            ButtonSegment(value: SilenceMode.silent, label: Text('Silent (DND)')),
                            ButtonSegment(value: SilenceMode.vibrate, label: Text('Vibrate')),
                          ],
                          selected: {selectedMode},
                          onSelectionChanged: (set) => setSheetState(() => selectedMode = set.first),
                          style: SegmentedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            selectedBackgroundColor: AppColors.primary.withValues(alpha: 0.15),
                            selectedForegroundColor: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 3,
                      ),
                      onPressed: () async {
                        final lat = double.tryParse(latController.text.trim()) ?? targetLat;
                        final lon = double.tryParse(lonController.text.trim()) ?? targetLon;
                        final zoneTitle = nameController.text.trim().isEmpty ? 'Saved Quiet Zone' : nameController.text.trim();

                        final ok = await PermissionGuard.checkAndPromptLocation(context, zoneName: zoneTitle);
                        if (!ok) return;

                        if (selectedMode != SilenceMode.normal && selectedMode != SilenceMode.vibrate) {
                          final dndOk = await PermissionGuard.checkAndPromptDnd(context, routineTitle: zoneTitle);
                          if (!dndOk) return;
                        }

                        final item = GeofenceLocationItem(
                          id: 'geo_${DateTime.now().millisecondsSinceEpoch}',
                          name: zoneTitle,
                          address: addressController.text.trim().isEmpty
                              ? 'GPS (${lat.toStringAsFixed(4)}, ${lon.toStringAsFixed(4)})'
                              : addressController.text.trim(),
                          latitude: lat,
                          longitude: lon,
                          radiusMeters: selectedRadius,
                          silenceMode: selectedMode,
                          isInside: false,
                          isEnabled: true,
                        );
                        await _locationRepo.addLocation(item);
                        await _locationRepo.checkGeofencesAgainstCoordinates(
                          _locationRepo.deviceLatitude,
                          _locationRepo.deviceLongitude,
                        );

                        if (context.mounted) {
                          Navigator.pop(ctx);
                          final dist = LocationRepository.calculateDistanceMeters(
                            _locationRepo.deviceLatitude,
                            _locationRepo.deviceLongitude,
                            lat,
                            lon,
                          );
                          final isInside = dist <= selectedRadius;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isInside
                                    ? '${item.name} saved! Device is inside perimeter (${dist.toInt()}m) — Phone automatically silenced!'
                                    : '${item.name} saved! Phone will automatically silent when entering ${selectedRadius.toInt()}m perimeter.',
                              ),
                              backgroundColor: AppColors.accentGreen,
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.check_circle_rounded),
                      label: const Text('Save Geofence Zone', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: _locationRepo,
      builder: (context, _) {
        final locations = _locationRepo.locations;
        final insideZone = locations.where((l) => l.isInside && l.isEnabled).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
          children: [
            // GPS Geofence Permission & Status Bar
            Builder(
              builder: (context) {
                final hasPerm = _locationRepo.hasLocationPermission;
                final isGpsOn = _locationRepo.isLocationServiceEnabled;

                final Color statusColor = !hasPerm
                    ? const Color(0xFFF59E0B)
                    : (!isGpsOn ? const Color(0xFFEF4444) : AppColors.accentGreen);

                final IconData statusIcon = !hasPerm
                    ? Icons.location_off_rounded
                    : (!isGpsOn ? Icons.gps_off_rounded : Icons.gps_fixed_rounded);

                final String statusTitle = !hasPerm
                    ? 'Location Permission Required'
                    : (!isGpsOn ? 'Device Location is Turned Off' : 'Mobile GPS Active');

                final String statusBadge = !hasPerm
                    ? 'ACTION NEEDED'
                    : (!isGpsOn ? 'TURN ON GPS' : 'LIVE');

                final String statusDesc = !hasPerm
                    ? 'Tap to grant location permission for automatic place silencing'
                    : (!isGpsOn
                        ? 'Device GPS is disabled. Tap to turn on Location in settings.'
                        : 'Lat: ${_locationRepo.deviceLatitude.toStringAsFixed(4)}, Lon: ${_locationRepo.deviceLongitude.toStringAsFixed(4)} (±${_locationRepo.deviceAccuracy.toInt()}m accuracy)');

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: !hasPerm || !isGpsOn
                          ? statusColor.withValues(alpha: 0.5)
                          : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                      width: !hasPerm || !isGpsOn ? 1.5 : 1.0,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(statusIcon, color: statusColor, size: 19),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    statusTitle,
                                    style: TextStyle(
                                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    statusBadge,
                                    style: TextStyle(
                                      color: statusColor,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 9,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              statusDesc,
                              style: TextStyle(
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (!hasPerm)
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                            foregroundColor: const Color(0xFFD97706),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            minimumSize: const Size(60, 32),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: _showPermissionRequestSheet,
                          child: const Text('Grant', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                        )
                      else if (!isGpsOn)
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFEF4444).withValues(alpha: 0.15),
                            foregroundColor: const Color(0xFFDC2626),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            minimumSize: const Size(60, 32),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: _showGpsTurnedOffDialog,
                          child: const Text('Turn On', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                        )
                      else
                        IconButton.filledTonal(
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                            foregroundColor: AppColors.primary,
                            padding: const EdgeInsets.all(8),
                            minimumSize: const Size(36, 36),
                          ),
                          tooltip: 'Refresh GPS Coordinates',
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          onPressed: () async {
                            final loc = await _locationRepo.refreshCurrentLocation();
                            if (context.mounted && loc != null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'GPS Refreshed: Lat ${loc['latitude']?.toStringAsFixed(4)}, Lon ${loc['longitude']?.toStringAsFixed(4)} (±${loc['accuracy']?.toInt()}m)',
                                  ),
                                  duration: const Duration(seconds: 2),
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              );
                            }
                          },
                        ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 12),

            // Auto-Silence on Arrival Master Switch Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _locationRepo.isAutoGeofenceActive
                      ? AppColors.primary.withValues(alpha: 0.5)
                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  width: _locationRepo.isAutoGeofenceActive ? 1.5 : 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isDark ? const Color(0x1F000000) : const Color(0x0617213A),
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
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: (_locationRepo.isAutoGeofenceActive ? AppColors.primary : AppColors.textMuted)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _locationRepo.isAutoGeofenceActive ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                          color: _locationRepo.isAutoGeofenceActive ? AppColors.primary : AppColors.textMuted,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    'Auto-Silence on Arrival',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: (_locationRepo.isAutoGeofenceActive ? AppColors.accentGreen : AppColors.textMuted)
                                        .withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    _locationRepo.isAutoGeofenceActive ? 'AUTO-SILENCE ON' : 'PAUSED',
                                    style: TextStyle(
                                      color: _locationRepo.isAutoGeofenceActive ? AppColors.accentGreen : AppColors.textMuted,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Silences phone automatically when you enter any monitored place, and restores normal sound when you leave.',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: _locationRepo.isAutoGeofenceActive,
                        activeTrackColor: AppColors.primary,
                        onChanged: (val) => _locationRepo.setAutoGeofenceActive(val),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Live Interactive Geofence Map Area
            _GeofenceMapArea(
              locations: locations,
              radarAnimation: _radarController,
              mapMode: _selectedMapMode,
              zoom: _mapZoom,
              selectedLocationId: _selectedLocationId,
              centerLat: _locationRepo.deviceLatitude,
              centerLon: _locationRepo.deviceLongitude,
              onZoomIn: () => setState(() => _mapZoom = (_mapZoom + 0.2).clamp(0.6, 2.0)),
              onZoomOut: () => setState(() => _mapZoom = (_mapZoom - 0.2).clamp(0.6, 2.0)),
              onToggleMode: () => setState(() => _selectedMapMode = (_selectedMapMode + 1) % 3),
              onSelectLocation: (id) => setState(() => _selectedLocationId = id),
              onMapPickLocation: (lat, lon) {
                _showAddGeofenceSheet(
                  initialLat: lat,
                  initialLon: lon,
                  initialName: 'Pinned Location',
                  initialAddress: 'Map GPS (${lat.toStringAsFixed(4)}, ${lon.toStringAsFixed(4)})',
                );
              },
              onOpenMapPicker: () async {
                final result = await showDialog<Map<String, dynamic>>(
                  context: context,
                  builder: (_) => _MapLocationPickerDialog(
                    initialLat: _locationRepo.deviceLatitude,
                    initialLon: _locationRepo.deviceLongitude,
                    existingLocations: locations,
                  ),
                );
                if (result != null) {
                  _showAddGeofenceSheet(
                    initialLat: result['latitude'] as double,
                    initialLon: result['longitude'] as double,
                    initialName: result['name'] as String,
                    initialAddress: result['address'] as String,
                  );
                }
              },
            ),
            const SizedBox(height: 12),

            // Radar Status Hero Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: insideZone.isNotEmpty
                      ? const [Color(0xFF065F46), Color(0xFF064E3B)]
                      : const [Color(0xFF312E81), Color(0xFF1E1B4B)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: insideZone.isNotEmpty ? const Color(0x33059669) : const Color(0x334F46E5),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircleAvatar(
                                radius: 3.5,
                                backgroundColor: insideZone.isNotEmpty ? AppColors.accentGreen : const Color(0xFF94A3B8),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  insideZone.isNotEmpty ? 'INSIDE GEOFENCE ZONE • SILENCED' : 'OUTSIDE GEOFENCE • SOUND RESTORED',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.radar_rounded, color: Colors.white, size: 20),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    insideZone.isNotEmpty ? insideZone.first.name : 'GPS Radar Active',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    insideZone.isNotEmpty
                        ? 'Phone silenced via Android Geofencing (${insideZone.first.silenceMode.label} mode) • ${_locationRepo.distanceTo(insideZone.first).toInt()}m from center'
                        : '${locations.where((l) => l.isEnabled).length} geofence boundaries monitored in background',
                    style: const TextStyle(color: Color(0xFFE0E7FF), fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Monitored Locations Section Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Monitored Locations',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: AppColors.primary),
                  onPressed: _showAddGeofenceSheet,
                  icon: const Icon(Icons.add_location_alt_rounded, size: 18),
                  label: const Text('Add Location', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            const SizedBox(height: 10),

            if (locations.isEmpty)
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
                child: Column(
                  children: [
                    Icon(Icons.location_off_rounded, size: 40, color: AppColors.primary.withValues(alpha: 0.4)),
                    const SizedBox(height: 12),
                    const Text(
                      'No geofences created yet',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Tap "Add Location" to create automatic quiet zones around your library, classes, or workspace.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF64748B), fontSize: 12.5),
                    ),
                  ],
                ),
              )
            else
              for (final loc in locations)
                _GeofenceCard(
                  location: loc,
                  distanceMeters: _locationRepo.distanceTo(loc),
                  onToggle: (val) async {
                    if (val) {
                      final ok = await PermissionGuard.checkAndPromptLocation(context, zoneName: loc.name);
                      if (!ok) return;
                      if (loc.silenceMode != SilenceMode.normal && loc.silenceMode != SilenceMode.vibrate) {
                        final dndOk = await PermissionGuard.checkAndPromptDnd(context, routineTitle: loc.name);
                        if (!dndOk) return;
                      }
                    }
                    _locationRepo.toggleLocation(loc.id, val);
                  },
                  onSimulateToggle: () => _locationRepo.toggleZoneSimulation(loc.id),
                  onDelete: () => _confirmDeleteLocation(context, loc),
                ),
          ],
        );
      },
    );
  }

  Future<void> _confirmDeleteLocation(BuildContext context, GeofenceLocationItem loc) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Quiet Zone?'),
        content: Text('Are you sure you want to delete "${loc.name}"? Location silencing for this area will be stopped.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _locationRepo.deleteLocation(loc.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Quiet zone "${loc.name}" deleted'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}

class _GeofenceMapArea extends StatelessWidget {
  final List<GeofenceLocationItem> locations;
  final Animation<double> radarAnimation;
  final int mapMode;
  final double zoom;
  final String? selectedLocationId;
  final double centerLat;
  final double centerLon;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onToggleMode;
  final ValueChanged<String> onSelectLocation;
  final void Function(double lat, double lon)? onMapPickLocation;
  final VoidCallback? onOpenMapPicker;

  const _GeofenceMapArea({
    required this.locations,
    required this.radarAnimation,
    required this.mapMode,
    required this.zoom,
    required this.selectedLocationId,
    required this.centerLat,
    required this.centerLon,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onToggleMode,
    required this.onSelectLocation,
    this.onMapPickLocation,
    this.onOpenMapPicker,
  });

  @override
  Widget build(BuildContext context) {
    final modeName = mapMode == 0 ? 'Radar Grid' : (mapMode == 1 ? 'Satellite Dark' : 'Terrain Map');

    return Container(
      height: 160,
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFF1E293B), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            // Custom Animated Vector Map Canvas with Tap-to-Pick Location
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) {
                  final renderBox = context.findRenderObject() as RenderBox?;
                  final size = renderBox?.size ?? const Size(360, 160);
                  final center = Offset(size.width / 2, size.height / 2);
                  final dx = details.localPosition.dx - center.dx;
                  final dy = details.localPosition.dy - center.dy;
                  final latOffset = -(dy / (100.0 * zoom)) * 0.003;
                  final lonOffset = (dx / (100.0 * zoom)) * 0.003;
                  final pickedLat = centerLat + latOffset;
                  final pickedLon = centerLon + lonOffset;
                  onMapPickLocation?.call(pickedLat, pickedLon);
                },
                child: AnimatedBuilder(
                  animation: radarAnimation,
                  builder: (context, _) {
                    return CustomPaint(
                      painter: _VectorMapPainter(
                        locations: locations,
                        radarValue: radarAnimation.value,
                        zoom: zoom,
                        mapMode: mapMode,
                        selectedId: selectedLocationId,
                      ),
                      size: Size.infinite,
                    );
                  },
                ),
              ),
            ),

            // Top Map Controls Overlay
            Positioned(
              top: 12,
              left: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xD90F172A),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF334155)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.layers_rounded, color: AppColors.primaryLight, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      modeName,
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),

            // Map Style Switcher & Random Spot Dice Button
            Positioned(
              top: 10,
              right: 12,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton.filledTonal(
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xD90F172A),
                      foregroundColor: const Color(0xFF38BDF8),
                      side: const BorderSide(color: Color(0xFF334155)),
                      padding: const EdgeInsets.all(8),
                    ),
                    tooltip: 'Open Interactive Real Map',
                    onPressed: onOpenMapPicker,
                    icon: const Icon(Icons.map_rounded, size: 16),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filledTonal(
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xD90F172A),
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Color(0xFF334155)),
                      padding: const EdgeInsets.all(8),
                    ),
                    tooltip: 'Switch Map View',
                    onPressed: onToggleMode,
                    icon: const Icon(Icons.style_rounded, size: 16),
                  ),
                ],
              ),
            ),

            // Zoom in / out controls
            Positioned(
              bottom: 12,
              right: 12,
              child: Column(
                children: [
                  _MapZoomBtn(icon: Icons.add_rounded, onTap: onZoomIn),
                  const SizedBox(height: 6),
                  _MapZoomBtn(icon: Icons.remove_rounded, onTap: onZoomOut),
                ],
              ),
            ),

            // Pinned Locations Counter
            Positioned(
              bottom: 14,
              left: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xD90F172A),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF334155)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircleAvatar(radius: 3, backgroundColor: AppColors.accentGreen),
                    const SizedBox(width: 6),
                    Text(
                      '${locations.length} Geofence Zones',
                      style: const TextStyle(color: Color(0xFFE2E8F0), fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),

            // Tap map hint pill (tap to open real map or pin)
            Positioned(
              bottom: 14,
              right: 48,
              child: InkWell(
                onTap: onOpenMapPicker,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xD90F172A),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF334155)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.touch_app_rounded, size: 12, color: Color(0xFF38BDF8)),
                      SizedBox(width: 4),
                      Text(
                        'Tap map to pin location',
                        style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapZoomBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _MapZoomBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: const Color(0xD90F172A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF334155)),
        ),
        alignment: Alignment.center,
        child: Icon(icon, color: Colors.white, size: 18),
      ),
    );
  }
}

class _VectorMapPainter extends CustomPainter {
  final List<GeofenceLocationItem> locations;
  final double radarValue;
  final double zoom;
  final int mapMode;
  final String? selectedId;

  _VectorMapPainter({
    required this.locations,
    required this.radarValue,
    required this.zoom,
    required this.mapMode,
    this.selectedId,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // 1. Draw Grid Lines
    final gridPaint = Paint()
      ..color = mapMode == 0
          ? const Color(0xFF1E293B)
          : const Color(0xFF172033)
      ..strokeWidth = 1.0;

    const step = 30.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // 2. Stylized Road / Terrain Curves
    final roadPaint = Paint()
      ..color = const Color(0xFF283548)
      ..strokeWidth = 3.0 * zoom
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..moveTo(0, size.height * 0.7)
      ..quadraticBezierTo(size.width * 0.4, size.height * 0.6, size.width * 0.6, size.height * 0.2)
      ..lineTo(size.width, size.height * 0.1);
    canvas.drawPath(path, roadPaint);

    final path2 = Path()
      ..moveTo(size.width * 0.2, size.height)
      ..quadraticBezierTo(size.width * 0.5, size.height * 0.5, size.width, size.height * 0.6);
    canvas.drawPath(path2, roadPaint);

    // 3. Radar Sweep Circle
    final maxRadius = math.min(size.width, size.height) * 0.55 * zoom;
    final sweepRadius = maxRadius * radarValue;

    final radarPaint = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.15 * (1.0 - radarValue))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(center, sweepRadius, radarPaint);

    // 4. Geofence Zones & Pins
    for (int i = 0; i < locations.length; i++) {
      final loc = locations[i];
      // Distribute pinned locations nicely across the canvas based on index
      final angle = (i * (2 * math.pi / (locations.isEmpty ? 1 : locations.length))) - 0.5;
      final dist = (55.0 + (i * 20.0)) * zoom;
      final locOffset = Offset(
        center.dx + math.cos(angle) * dist,
        center.dy + math.sin(angle) * dist,
      );

      final radiusPx = (loc.radiusMeters / 150.0 * 35.0) * zoom;
      final zoneColor = loc.isInside ? AppColors.accentGreen : AppColors.primary;

      // Geofence Radius Area Circle
      final zoneFill = Paint()
        ..color = zoneColor.withValues(alpha: loc.isInside ? 0.25 : 0.12)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(locOffset, radiusPx, zoneFill);

      final zoneBorder = Paint()
        ..color = zoneColor.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawCircle(locOffset, radiusPx, zoneBorder);

      // Pin Marker
      final pinBg = Paint()..color = zoneColor;
      canvas.drawCircle(locOffset, 7.0, pinBg);

      final pinCore = Paint()..color = Colors.white;
      canvas.drawCircle(locOffset, 3.0, pinCore);
    }

    // 5. User Current Position Dot (Center)
    final userRing = Paint()
      ..color = AppColors.primaryLight.withValues(alpha: 0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0;
    canvas.drawCircle(center, 12.0, userRing);

    final userDot = Paint()..color = AppColors.primaryLight;
    canvas.drawCircle(center, 6.0, userDot);

    final userCore = Paint()..color = Colors.white;
    canvas.drawCircle(center, 2.5, userCore);
  }

  @override
  bool shouldRepaint(covariant _VectorMapPainter oldDelegate) => true;
}

class _GeofenceCard extends StatelessWidget {
  final GeofenceLocationItem location;
  final double distanceMeters;
  final ValueChanged<bool> onToggle;
  final VoidCallback onSimulateToggle;
  final VoidCallback onDelete;

  const _GeofenceCard({
    required this.location,
    required this.distanceMeters,
    required this.onToggle,
    required this.onSimulateToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = location.isInside ? AppColors.accentGreen : AppColors.primary;
    final distanceStr = distanceMeters < 1000
        ? '${distanceMeters.toInt()}m'
        : '${(distanceMeters / 1000).toStringAsFixed(1)} km';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: location.isInside
              ? activeColor.withValues(alpha: 0.6)
              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          width: location.isInside ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0x1F000000) : const Color(0x0617213A),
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
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: activeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  location.isInside ? Icons.place_rounded : Icons.location_on_outlined,
                  color: activeColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            location.name,
                            style: TextStyle(
                              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (location.isInside) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.greenLight,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'CURRENTLY HERE',
                              style: TextStyle(
                                color: AppColors.greenDark,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      location.address,
                      style: TextStyle(
                        color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                        fontSize: 12,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Icon(
                          location.isInside ? Icons.near_me_rounded : Icons.navigation_rounded,
                          size: 13,
                          color: location.isInside ? AppColors.accentGreen : AppColors.primary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            location.isInside
                                ? 'Device inside perimeter (${distanceMeters.toInt()}m from center)'
                                : '$distanceStr away from device',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: location.isInside ? FontWeight.w700 : FontWeight.w500,
                              color: location.isInside
                                  ? AppColors.accentGreen
                                  : (isDark ? AppColors.darkTextSecondary : const Color(0xFF64748B)),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: location.isEnabled,
                activeTrackColor: AppColors.primary,
                onChanged: onToggle,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.adjust_rounded, size: 14, color: activeColor),
                  const SizedBox(width: 4),
                  Text(
                    '${location.radiusMeters.toInt()}m',
                    style: TextStyle(
                      color: isDark ? AppColors.darkTextPrimary : const Color(0xFF334155),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: activeColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: activeColor.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      '${location.silenceMode.label} on enter',
                      style: TextStyle(color: activeColor, fontSize: 10.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Test Simulation Button (Enters / Exits Zone)
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      backgroundColor: location.isInside
                          ? AppColors.errorRed.withValues(alpha: 0.12)
                          : AppColors.accentGreen.withValues(alpha: 0.12),
                      foregroundColor: location.isInside ? AppColors.errorRed : AppColors.accentGreen,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: const Size(60, 32),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: onSimulateToggle,
                    child: Text(
                      location.isInside ? 'Exit Zone' : 'Test Enter',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 4),
                    IconButton(
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.textMuted),
                    onPressed: onDelete,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MapLocationPickerDialog extends StatefulWidget {
  final double initialLat;
  final double initialLon;
  final List<GeofenceLocationItem> existingLocations;

  const _MapLocationPickerDialog({
    required this.initialLat,
    required this.initialLon,
    required this.existingLocations,
  });

  @override
  State<_MapLocationPickerDialog> createState() => _MapLocationPickerDialogState();
}

class _MapLocationPickerDialogState extends State<_MapLocationPickerDialog> {
  late double _selectedLat;
  late double _selectedLon;
  late final TextEditingController _nameController;
  late final TextEditingController _searchController;
  late final MapController _mapController;

  bool _isSearching = false;
  bool _isLocating = false;
  List<Map<String, dynamic>> _searchResults = [];
  String? _selectedAddress;
  double _zoom = 15.0;
  bool _isTest = false;
  String _mapStyle = 'roadmap'; // 'roadmap', 'satellite', 'terrain', 'osm'

  String get _tileUrl {
    switch (_mapStyle) {
      case 'satellite':
        return 'https://mt{s}.google.com/vt/lyrs=y&x={x}&y={y}&z={z}';
      case 'terrain':
        return 'https://mt{s}.google.com/vt/lyrs=p&x={x}&y={y}&z={z}';
      case 'osm':
        return 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
      case 'roadmap':
      default:
        return 'https://mt{s}.google.com/vt/lyrs=m&x={x}&y={y}&z={z}';
    }
  }

  List<String> get _subdomains {
    if (_mapStyle == 'osm') return const [];
    return const ['0', '1', '2', '3'];
  }

  Widget _buildLayerChip(String label, String style, IconData icon) {
    final isSelected = _mapStyle == style;
    return GestureDetector(
      onTap: () {
        if (_mapStyle != style) {
          setState(() {
            _mapStyle = style;
          });
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3.5),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF4285F4) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 11,
              color: isSelected ? Colors.white : const Color(0xFF94A3B8),
            ),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? Colors.white : const Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _selectedLat = widget.initialLat;
    _selectedLon = widget.initialLon;
    _nameController = TextEditingController(text: 'Selected Location');
    _searchController = TextEditingController();
    _mapController = MapController();
    _isTest = WidgetsBinding.instance.runtimeType.toString().toLowerCase().contains('test');

    // Automatically detect real user coordinates and reverse-geocode immediately
    _autoDetectRealUserLocation();
  }

  Future<void> _autoDetectRealUserLocation() async {
    final repo = LocationRepository();
    if (repo.hasLocationPermission && repo.isLocationServiceEnabled) {
      if (mounted) setState(() => _isLocating = true);
      final loc = await repo.refreshCurrentLocation();
      if (!mounted) return;
      if (loc != null) {
        final lat = loc['latitude'] ?? _selectedLat;
        final lon = loc['longitude'] ?? _selectedLon;
        setState(() {
          _selectedLat = lat;
          _selectedLon = lon;
          _isLocating = false;
        });
        if (!_isTest) {
          try {
            _mapController.move(LatLng(lat, lon), 15.5);
          } catch (_) {}
        }
        _reverseGeocode(lat, lon);
        return;
      }
      setState(() => _isLocating = false);
    }
    _reverseGeocode(_selectedLat, _selectedLon);
  }

  Future<void> _reverseGeocode(double lat, double lon) async {
    try {
      final addr = await LocationRepository().reverseGeocodeCoordinates(lat, lon);
      if (addr != null && addr.isNotEmpty && mounted) {
        final firstPart = addr.split(',').first.trim();
        setState(() {
          _selectedAddress = addr;
          if (_nameController.text.isEmpty ||
              _nameController.text == 'Selected Location' ||
              _nameController.text == 'My Current Location') {
            _nameController.text = firstPart;
          }
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _performSearch(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      setState(() => _searchResults = []);
      return;
    }
    setState(() => _isSearching = true);

    // 1. First try Komoot Photon (Fast, free OpenStreetMap search engine)
    try {
      final photonUri = Uri.parse('https://photon.komoot.io/api/?q=${Uri.encodeComponent(q)}&limit=6');
      final pRes = await http.get(photonUri).timeout(const Duration(seconds: 4));
      if (pRes.statusCode == 200) {
        final pData = jsonDecode(pRes.body);
        final features = pData['features'] as List?;
        if (features != null && features.isNotEmpty && mounted) {
          final results = features.map<Map<String, dynamic>>((f) {
            final geom = f['geometry'] as Map<String, dynamic>?;
            final coords = geom?['coordinates'] as List?;
            final lon = (coords?[0] as num?)?.toDouble() ?? 0.0;
            final lat = (coords?[1] as num?)?.toDouble() ?? 0.0;
            final props = f['properties'] as Map<String, dynamic>? ?? {};
            final name = props['name'] as String? ?? q;
            final street = props['street'] as String?;
            final city = props['city'] as String? ?? props['district'] as String?;
            final country = props['country'] as String?;
            final addressParts = [name, street, city, country].where((p) => p != null && p.isNotEmpty).toList();
            return {
              'name': name,
              'address': addressParts.join(', '),
              'latitude': lat,
              'longitude': lon,
            };
          }).where((r) => r['latitude'] != 0.0 && r['longitude'] != 0.0).toList();

          if (results.isNotEmpty) {
            setState(() {
              _searchResults = results;
              _isSearching = false;
            });
            return;
          }
        }
      }
    } catch (_) {}

    // 2. Fallback to OpenStreetMap Nominatim
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(q)}&format=json&limit=5&addressdetails=1',
      );
      final response = await http.get(
        uri,
        headers: {'User-Agent': 'SilenceSync-AndroidApp/1.0 (contact@silencesync.app)'},
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        if (mounted) {
          setState(() {
            _searchResults = data.map((item) {
              final lat = double.tryParse(item['lat']?.toString() ?? '0') ?? 0.0;
              final lon = double.tryParse(item['lon']?.toString() ?? '0') ?? 0.0;
              final name = item['name'] ?? item['display_name']?.toString().split(',').first ?? q;
              final address = item['display_name'] ?? '';
              return {
                'name': name.toString(),
                'address': address.toString(),
                'latitude': lat,
                'longitude': lon,
              };
            }).toList();
            _isSearching = false;
          });
        }
        return;
      }
    } catch (_) {}
    if (mounted) {
      setState(() {
        _isSearching = false;
        _searchResults = [];
      });
    }
  }

  void _selectSearchResult(Map<String, dynamic> item) {
    final lat = item['latitude'] as double;
    final lon = item['longitude'] as double;
    final name = item['name'] as String;
    final address = item['address'] as String;

    setState(() {
      _selectedLat = lat;
      _selectedLon = lon;
      _nameController.text = name;
      _selectedAddress = address;
      _searchResults = [];
      _searchController.text = name;
    });

    if (!_isTest) {
      try {
        _mapController.move(LatLng(lat, lon), 15.5);
      } catch (_) {}
    }
  }

  Future<void> _resetToDeviceGps() async {
    final repo = LocationRepository();
    if (!repo.hasLocationPermission) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please allow Location permission in Geofencing first.')),
      );
      return;
    }
    if (!repo.isLocationServiceEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Device Location (GPS) is turned off.')),
      );
      return;
    }
    setState(() => _isLocating = true);
    final loc = await repo.refreshCurrentLocation();
    if (!mounted) return;
    setState(() => _isLocating = false);
    if (loc != null) {
      final lat = loc['latitude'] ?? widget.initialLat;
      final lon = loc['longitude'] ?? widget.initialLon;
      setState(() {
        _selectedLat = lat;
        _selectedLon = lon;
        _nameController.text = 'My Current Location';
        _selectedAddress = 'Current Position (${lat.toStringAsFixed(4)}, ${lon.toStringAsFixed(4)})';
        _searchResults = [];
      });
      if (!_isTest) {
        try {
          _mapController.move(LatLng(lat, lon), 16.0);
        } catch (_) {}
      }
      _reverseGeocode(lat, lon);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final distMeters = LocationRepository.calculateDistanceMeters(
      widget.initialLat,
      widget.initialLon,
      _selectedLat,
      _selectedLon,
    ).toInt();

    final distStr = distMeters < 1000 ? '${distMeters}m' : '${(distMeters / 1000).toStringAsFixed(1)}km';

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.of(context).size.height * 0.90,
        ),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4285F4).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.public_rounded, color: Color(0xFF4285F4), size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              'Select Any Location on Map',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF4285F4).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFF4285F4).withValues(alpha: 0.35)),
                            ),
                            child: const Text(
                              'GOOGLE MAPS',
                              style: TextStyle(
                                color: Color(0xFF4285F4),
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'Search worldwide or tap anywhere to place pin',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Live Global Search Bar
            TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: _performSearch,
              decoration: InputDecoration(
                hintText: 'Search city, landmark, or address worldwide...',
                hintStyle: TextStyle(
                  fontSize: 12.5,
                  color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                ),
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isSearching)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                        ),
                      )
                    else ...[
                      if (_searchController.text.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 16),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchResults = []);
                          },
                        ),
                      IconButton(
                        icon: const Icon(Icons.search_rounded, size: 20, color: Color(0xFF4285F4)),
                        onPressed: () => _performSearch(_searchController.text),
                      ),
                    ],
                    IconButton(
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18, color: AppColors.primary),
                      onPressed: () => _performSearch(_searchController.text),
                    ),
                  ],
                ),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
              style: TextStyle(
                fontSize: 13,
                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              ),
            ),

            // Search Results Dropdown List
            if (_searchResults.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 6),
                constraints: const BoxConstraints(maxHeight: 140),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  itemCount: _searchResults.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (ctx, index) {
                    final item = _searchResults[index];
                    return ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      leading: const Icon(Icons.location_on_rounded, size: 16, color: AppColors.primary),
                      title: Text(
                        item['name'] as String,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        item['address'] as String,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => _selectSearchResult(item),
                    );
                  },
                ),
              ),

            const SizedBox(height: 10),

            // Interactive Map Area (Google Maps + Gesture Tap)
            Flexible(
              child: Container(
                constraints: const BoxConstraints(minHeight: 180, maxHeight: 360),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFF1E293B), width: 1.5),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Stack(
                    children: [
                      // Google Maps Tile Layer or Test Canvas Fallback
                      if (!_isTest)
                        FlutterMap(
                          key: ValueKey(_mapStyle),
                          mapController: _mapController,
                          options: MapOptions(
                            initialCenter: LatLng(_selectedLat, _selectedLon),
                            initialZoom: _zoom,
                            minZoom: 3.0,
                            maxZoom: 19.5,
                            onTap: (tapPosition, point) {
                              final lat = double.parse(point.latitude.toStringAsFixed(5));
                              final lon = double.parse(point.longitude.toStringAsFixed(5));
                              setState(() {
                                _selectedLat = lat;
                                _selectedLon = lon;
                                _selectedAddress =
                                    'Selected on Google Map (${lat.toStringAsFixed(4)}, ${lon.toStringAsFixed(4)})';
                              });
                              _reverseGeocode(lat, lon);
                            },
                          ),
                          children: [
                            TileLayer(
                              urlTemplate: _tileUrl,
                              subdomains: _subdomains,
                              userAgentPackageName: 'com.example.silencesync',
                              maxZoom: 20,
                            ),
                            // Circle perimeter representing 150m geofence silence radius
                            CircleLayer(
                              circles: [
                                CircleMarker(
                                  point: LatLng(_selectedLat, _selectedLon),
                                  radius: 150,
                                  useRadiusInMeter: true,
                                  color: AppColors.primary.withValues(alpha: 0.22),
                                  borderColor: AppColors.primary,
                                  borderStrokeWidth: 2,
                                ),
                              ],
                            ),
                            // Markers for other existing geofences
                            MarkerLayer(
                              markers: [
                                for (final loc in widget.existingLocations)
                                  Marker(
                                    point: LatLng(loc.latitude, loc.longitude),
                                    width: 28,
                                    height: 28,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: AppColors.accentGreen.withValues(alpha: 0.8),
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white, width: 1.5),
                                      ),
                                      child: const Icon(Icons.place_rounded, color: Colors.white, size: 16),
                                    ),
                                  ),
                                // Selected Location Pin
                                Marker(
                                  point: LatLng(_selectedLat, _selectedLon),
                                  width: 44,
                                  height: 44,
                                  child: const Icon(
                                    Icons.location_on_rounded,
                                    color: Color(0xFFEA4335),
                                    size: 40,
                                    shadows: [
                                      Shadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 3)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        )
                      else
                        // Offline/Test Canvas
                        LayoutBuilder(
                          builder: (context, constraints) {
                            return GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapUp: (details) {
                                final center = Offset(constraints.maxWidth / 2, constraints.maxHeight / 2);
                                final dx = details.localPosition.dx - center.dx;
                                final dy = details.localPosition.dy - center.dy;
                                final latOffset = -(dy / 90.0) * 0.005;
                                final lonOffset = (dx / 90.0) * 0.005;
                                setState(() {
                                  _selectedLat = double.parse((widget.initialLat + latOffset).toStringAsFixed(5));
                                  _selectedLon = double.parse((widget.initialLon + lonOffset).toStringAsFixed(5));
                                });
                              },
                              child: CustomPaint(
                                painter: _PickerMapPainter(
                                  baseLat: widget.initialLat,
                                  baseLon: widget.initialLon,
                                  selectedLat: _selectedLat,
                                  selectedLon: _selectedLon,
                                  pulseValue: 0.5,
                                  zoom: 1.0,
                                  existingLocations: widget.existingLocations,
                                ),
                                size: Size.infinite,
                              ),
                            );
                          },
                        ),

                      // Top Map Badges (Tap to Pin)
                      Positioned(
                        top: 10,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xD90F172A),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF334155)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.touch_app_rounded, color: Color(0xFF38BDF8), size: 13),
                              SizedBox(width: 5),
                              Text(
                                'Tap to pin',
                                style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Top-Right Google Maps Layer Selector (Roadmap / Satellite / Terrain)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: const Color(0xD90F172A),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF334155)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildLayerChip('Map', 'roadmap', Icons.map_outlined),
                              _buildLayerChip('Satellite', 'satellite', Icons.satellite_alt_rounded),
                              _buildLayerChip('Terrain', 'terrain', Icons.terrain_rounded),
                              _buildLayerChip('OSM', 'osm', Icons.layers_outlined),
                            ],
                          ),
                        ),
                      ),

                      // Floating Map Controls: Zoom in, Zoom out, Center GPS
                      Positioned(
                        bottom: 10,
                        right: 10,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _MapZoomBtn(
                              icon: _isLocating ? Icons.hourglass_top_rounded : Icons.my_location_rounded,
                              onTap: _isLocating ? () {} : _resetToDeviceGps,
                            ),
                            const SizedBox(height: 5),
                            _MapZoomBtn(
                              icon: Icons.add_rounded,
                              onTap: () {
                                if (!_isTest) {
                                  try {
                                    _mapController.move(
                                      LatLng(_selectedLat, _selectedLon),
                                      (_mapController.camera.zoom + 1).clamp(3.0, 18.0),
                                    );
                                  } catch (_) {}
                                }
                              },
                            ),
                            const SizedBox(height: 5),
                            _MapZoomBtn(
                              icon: Icons.remove_rounded,
                              onTap: () {
                                if (!_isTest) {
                                  try {
                                    _mapController.move(
                                      LatLng(_selectedLat, _selectedLon),
                                      (_mapController.camera.zoom - 1).clamp(3.0, 18.0),
                                    );
                                  } catch (_) {}
                                }
                              },
                            ),
                          ],
                        ),
                      ),

                      // Coordinates badge at bottom-left
                      Positioned(
                        bottom: 10,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xD90F172A),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFF334155)),
                          ),
                          child: Text(
                            '${_selectedLat.toStringAsFixed(4)}, ${_selectedLon.toStringAsFixed(4)} · $distStr away',
                            style: const TextStyle(
                              color: Color(0xFFE2E8F0),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Location Name Input
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: 'Location Name',
                labelStyle: TextStyle(
                  fontSize: 12,
                  color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                ),
                prefixIcon: const Icon(Icons.drive_file_rename_outline_rounded, size: 18),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      final name = _nameController.text.trim().isEmpty
                          ? 'Selected Location'
                          : _nameController.text.trim();
                      final address = _selectedAddress ??
                          '$name · Google Map (${_selectedLat.toStringAsFixed(4)}, ${_selectedLon.toStringAsFixed(4)})';
                      Navigator.of(context).pop({
                        'latitude': _selectedLat,
                        'longitude': _selectedLon,
                        'name': name,
                        'address': address,
                      });
                    },
                    icon: const Icon(Icons.check_circle_rounded, size: 18),
                    label: const Text(
                      'Select This Location',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerMapPainter extends CustomPainter {
  final double baseLat;
  final double baseLon;
  final double selectedLat;
  final double selectedLon;
  final double pulseValue;
  final double zoom;
  final List<GeofenceLocationItem> existingLocations;

  _PickerMapPainter({
    required this.baseLat,
    required this.baseLon,
    required this.selectedLat,
    required this.selectedLon,
    required this.pulseValue,
    required this.zoom,
    required this.existingLocations,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // 1. Grid Background
    final gridPaint = Paint()
      ..color = const Color(0xFF1E293B)
      ..strokeWidth = 1.0;

    const step = 28.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // 2. Road Curves
    final roadPaint = Paint()
      ..color = const Color(0xFF243044)
      ..strokeWidth = 3.0 * zoom
      ..style = PaintingStyle.stroke;

    final path1 = Path()
      ..moveTo(0, size.height * 0.4)
      ..quadraticBezierTo(size.width * 0.4, size.height * 0.7, size.width, size.height * 0.3);
    canvas.drawPath(path1, roadPaint);

    final path2 = Path()
      ..moveTo(size.width * 0.3, 0)
      ..quadraticBezierTo(size.width * 0.6, size.height * 0.5, size.width * 0.8, size.height);
    canvas.drawPath(path2, roadPaint);

    // 3. User Base GPS Center Dot
    final baseDot = Paint()..color = const Color(0xFF64748B);
    canvas.drawCircle(center, 5.0, baseDot);
    final baseCore = Paint()..color = Colors.white;
    canvas.drawCircle(center, 2.0, baseCore);

    // 4. Other Existing Geofences
    for (int i = 0; i < existingLocations.length; i++) {
      final loc = existingLocations[i];
      final dLat = loc.latitude - baseLat;
      final dLon = loc.longitude - baseLon;
      final px = center.dx + (dLon / 0.005) * (90.0 * zoom);
      final py = center.dy - (dLat / 0.005) * (90.0 * zoom);

      if (px >= -20 && px <= size.width + 20 && py >= -20 && py <= size.height + 20) {
        final locOffset = Offset(px, py);
        final haloPaint = Paint()
          ..color = AppColors.primary.withValues(alpha: 0.15)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(locOffset, 14.0 * zoom, haloPaint);

        final markerPaint = Paint()..color = AppColors.primary;
        canvas.drawCircle(locOffset, 4.0, markerPaint);
      }
    }

    // 5. Selected Location Pin & Pulsing Radius
    final selDLat = selectedLat - baseLat;
    final selDLon = selectedLon - baseLon;
    final selPx = center.dx + (selDLon / 0.005) * (90.0 * zoom);
    final selPy = center.dy - (selDLat / 0.005) * (90.0 * zoom);
    final selOffset = Offset(selPx, selPy);

    // Pulse Ring
    final pulseRadius = 18.0 + (pulseValue * 14.0);
    final pulsePaint = Paint()
      ..color = const Color(0xFFF59E0B).withValues(alpha: (1.0 - pulseValue) * 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(selOffset, pulseRadius, pulsePaint);

    // Simulated 150m perimeter zone circle
    final zoneRadius = 38.0 * zoom;
    final zoneFill = Paint()
      ..color = const Color(0xFFF59E0B).withValues(alpha: 0.15)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(selOffset, zoneRadius, zoneFill);

    final zoneBorder = Paint()
      ..color = const Color(0xFFF59E0B).withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(selOffset, zoneRadius, zoneBorder);

    // Target Pin Crosshair / Marker
    final pinPaint = Paint()
      ..color = const Color(0xFFF59E0B)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(selOffset, 8.0, pinPaint);

    final pinInner = Paint()..color = Colors.white;
    canvas.drawCircle(selOffset, 3.5, pinInner);

    // Target reticle lines
    final reticlePaint = Paint()
      ..color = const Color(0xFFF59E0B).withValues(alpha: 0.7)
      ..strokeWidth = 1.2;
    canvas.drawLine(Offset(selOffset.dx - 12, selOffset.dy), Offset(selOffset.dx + 12, selOffset.dy), reticlePaint);
    canvas.drawLine(Offset(selOffset.dx, selOffset.dy - 12), Offset(selOffset.dx, selOffset.dy + 12), reticlePaint);
  }

  @override
  bool shouldRepaint(covariant _PickerMapPainter oldDelegate) {
    return oldDelegate.selectedLat != selectedLat ||
        oldDelegate.selectedLon != selectedLon ||
        oldDelegate.pulseValue != pulseValue ||
        oldDelegate.zoom != zoom;
  }
}
