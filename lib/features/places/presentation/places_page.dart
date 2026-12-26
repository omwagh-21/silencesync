import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import '../../../core/services/permission_guard.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/utils/map_tile_config.dart';
import '../../../core/utils/runtime_utils.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../custom_config.dart';
import '../../location/data/location_repository.dart';
import 'add_place_sheet.dart';

/// Dedicated main navigation tab: PLACES.
/// Manages GPS-based quiet zones, geofences, interactive flutter_map preview,
/// layer modes (roadmap, satellite, terrain, OSM, radar/grid), monitoring status,
/// and the 5-step Add Place wizard.
class PlacesPage extends StatefulWidget {
  final LocationRepository locationRepo;
  final bool isActiveTab;

  const PlacesPage({
    super.key,
    required this.locationRepo,
    this.isActiveTab = true,
  });

  @override
  State<PlacesPage> createState() => _PlacesPageState();
}

class _PlacesPageState extends State<PlacesPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final MapController _mapController = MapController();
  late final AnimationController _radarController;
  String _mapMode = 'roadmap'; // roadmap, satellite, terrain, osm, radar
  bool _isTest = false;
  bool _isAppResumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _isTest = isFlutterTestEnvironment;
    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    if (_isTest) {
      _radarController.value = 0.45;
    } else {
      _syncRadarAnimation();
      if (widget.isActiveTab) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.locationRepo.checkPermissionsAndServices();
        });
      }
    }
  }

  void _syncRadarAnimation() {
    if (_isTest) return;
    final shouldAnimate = _isAppResumed && widget.isActiveTab && _mapMode == 'radar';
    if (shouldAnimate) {
      if (!_radarController.isAnimating) {
        _radarController.repeat();
      }
    } else if (_radarController.isAnimating) {
      _radarController.stop();
    }
  }

  @override
  void didUpdateWidget(covariant PlacesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActiveTab != oldWidget.isActiveTab) {
      _syncRadarAnimation();
      if (widget.isActiveTab && !_isTest) {
        widget.locationRepo.checkPermissionsAndServices();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _isAppResumed = true;
      _syncRadarAnimation();
      if (widget.isActiveTab && !_isTest) {
        widget.locationRepo.checkPermissionsAndServices();
        widget.locationRepo.refreshCurrentLocation();
      }
    } else if (state == AppLifecycleState.paused) {
      _isAppResumed = false;
      _syncRadarAnimation();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _mapController.dispose();
    _radarController.dispose();
    super.dispose();
  }

  String get _tileUrl => MapTileConfig.tileUrl(_mapMode);

  List<String> get _subdomains => MapTileConfig.subdomains(_mapMode);

  ({String title, String subtitle, Color color, IconData icon}) _monitoringStatus() {
    final repo = widget.locationRepo;
    if (!repo.hasLocationPermission) {
      return (
        title: 'Location permission missing',
        subtitle: 'Allow Location so QuietTime can detect when you enter a saved place.',
        color: AppColors.warning,
        icon: Icons.location_off_outlined,
      );
    }
    if (!repo.isLocationServiceEnabled) {
      return (
        title: 'GPS disabled',
        subtitle: 'Turn on device Location (GPS) to trigger automatic place silencing.',
        color: AppColors.error,
        icon: Icons.gps_off_rounded,
      );
    }
    if (!repo.isAutoGeofenceActive) {
      return (
        title: 'Monitoring paused',
        subtitle: 'Turn on monitoring to automatically apply sound rules at saved places.',
        color: AppColors.secondary,
        icon: Icons.pause_circle_outline_rounded,
      );
    }
    if (repo.locations.isEmpty) {
      return (
        title: 'No saved places',
        subtitle: 'Tap Add Place to create your first GPS quiet zone.',
        color: AppColors.primary(context),
        icon: Icons.add_location_alt_outlined,
      );
    }
    return (
      title: 'Location monitoring active',
      subtitle: 'Automatically adjusting sound when entering or leaving saved places.',
      color: AppColors.success,
      icon: Icons.my_location_rounded,
    );
  }

  Future<void> _openAddPlace({GeofenceLocationItem? existing, double? lat, double? lon}) async {
    if (!widget.locationRepo.hasLocationPermission || !widget.locationRepo.isLocationServiceEnabled) {
      final ok = await PermissionGuard.checkAndPromptLocation(context);
      await widget.locationRepo.checkPermissionsAndServices();
      if (!ok && mounted && !widget.locationRepo.hasLocationPermission) return;
    }
    if (!mounted) return;
    await AddPlaceSheet.show(
      context,
      locationRepo: widget.locationRepo,
      existingPlace: existing,
      initialLat: lat,
      initialLon: lon,
    );
  }

  Future<void> _confirmDelete(GeofenceLocationItem place) async {
    final ok = await AppConfirmationDialog.show(
      context,
      title: 'Delete Place?',
      message: 'Remove "${place.name}" and stop automatic sound changes here?',
      confirmLabel: 'Delete',
      isDestructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (ok == true) {
      await widget.locationRepo.deleteLocation(place.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primary(context);

    return ListenableBuilder(
      listenable: widget.locationRepo,
      builder: (context, _) {
        final repo = widget.locationRepo;
        final places = repo.locations;
        final activeCount = places.where((p) => p.isEnabled).length;
        final status = _monitoringStatus();

        return Scaffold(
          backgroundColor: AppColors.background(context),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'places_add_place_fab',
            onPressed: () => _openAddPlace(),
            icon: const Icon(Icons.add_location_alt_rounded),
            label: const Text(
              'Add Place',
              style: TextStyle(fontFamily: AppTypography.fontFamily, fontWeight: FontWeight.w600),
            ),
          ),
          body: SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  sliver: SliverList.list(
                    children: [
                // Header
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            CustomConfig.placesScreenTitle,
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: CustomConfig.headlineLargeFontSize,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                              color: AppColors.textPrimary(context),
                            ),
                          ),
                          Text(
                            CustomConfig.placesScreenSubtitle,
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 13,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh GPS',
                      onPressed: () async {
                        await repo.checkPermissionsAndServices();
                        await repo.refreshCurrentLocation();
                      },
                      icon: Icon(Icons.refresh_rounded, color: AppColors.textSecondary(context)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Status Card + Monitoring Toggle + Counts
                AppSurfaceCard(
                  borderColor: status.color.withValues(alpha: 0.35),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: status.color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(Spacing.radiusSm),
                            ),
                            child: Icon(status.icon, color: status.color, size: 21),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  status.title,
                                  style: TextStyle(
                                    fontFamily: AppTypography.fontFamily,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary(context),
                                  ),
                                ),
                                Text(
                                  status.subtitle,
                                  style: TextStyle(
                                    fontFamily: AppTypography.fontFamily,
                                    fontSize: 12,
                                    color: AppColors.textSecondary(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          CommonSwitch(
                            value: repo.isAutoGeofenceActive,
                            activeColor: AppColors.success,
                            onChanged: (val) async {
                              if (val && !repo.hasLocationPermission) {
                                await repo.requestDeviceLocationPermission();
                              }
                              repo.setAutoGeofenceActive(val);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Divider(height: 1, color: AppColors.divider(context)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _StatPill(label: 'Saved places', value: '${places.length}'),
                          const SizedBox(width: 10),
                          _StatPill(label: 'Active', value: '$activeCount'),
                          const Spacer(),
                          if (!repo.hasLocationPermission)
                            TextButton(
                              onPressed: repo.requestDeviceLocationPermission,
                              child: const Text('Grant Access'),
                            )
                          else if (!repo.isLocationServiceEnabled)
                            TextButton(
                              onPressed: repo.openLocationSettings,
                              child: const Text('Turn On GPS'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Map Preview Card (flutter_map + Radar mode)
                Container(
                  height: 220,
                  decoration: BoxDecoration(
                    color: AppColors.darkCard,
                    borderRadius: BorderRadius.circular(Spacing.radiusXl),
                    border: Border.all(color: AppColors.divider(context)),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(Spacing.radiusXl),
                    child: Stack(
                      children: [
                        if (_mapMode == 'radar' || _isTest)
                          AnimatedBuilder(
                            animation: _radarController,
                            builder: (_, _) => CustomPaint(
                              painter: _RadarPreviewPainter(
                                places: places,
                                pulse: _radarController.value,
                              ),
                              size: Size.infinite,
                            ),
                          )
                        else
                          FlutterMap(
                            key: ValueKey(_mapMode),
                            mapController: _mapController,
                            options: MapOptions(
                              initialCenter: LatLng(repo.deviceLatitude, repo.deviceLongitude),
                              initialZoom: 14.5,
                              onTap: (_, point) => _openAddPlace(
                                lat: point.latitude,
                                lon: point.longitude,
                              ),
                            ),
                            children: [
                              TileLayer(
                                urlTemplate: _tileUrl,
                                subdomains: _subdomains,
                                userAgentPackageName: 'com.example.silencesync',
                              ),
                              CircleLayer(
                                circles: [
                                  for (final p in places)
                                    CircleMarker(
                                      point: LatLng(p.latitude, p.longitude),
                                      radius: p.radiusMeters,
                                      useRadiusInMeter: true,
                                      color: (p.isInside && p.isEnabled ? AppColors.success : primary)
                                          .withValues(alpha: 0.22),
                                      borderColor: p.isInside && p.isEnabled ? AppColors.success : primary,
                                      borderStrokeWidth: 2,
                                    ),
                                ],
                              ),
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: LatLng(repo.deviceLatitude, repo.deviceLongitude),
                                    width: 22,
                                    height: 22,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: primary,
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white, width: 2.5),
                                      ),
                                    ),
                                  ),
                                  for (final p in places)
                                    Marker(
                                      point: LatLng(p.latitude, p.longitude),
                                      width: 34,
                                      height: 34,
                                      child: Icon(
                                        Icons.location_on_rounded,
                                        color: p.isInside ? AppColors.success : AppColors.error,
                                        size: 32,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        // Layer switcher
                        Positioned(
                          top: 10,
                          left: 10,
                          right: 10,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: const Color(0xCC0B1220),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final layer in [
                                    ('Map', 'roadmap'),
                                    ('Satellite', 'satellite'),
                                    ('Terrain', 'terrain'),
                                    ('OSM', 'osm'),
                                    ('Radar', 'radar'),
                                  ])
                                    InkWell(
                                      borderRadius: BorderRadius.circular(7),
                                      onTap: () {
                                        setState(() => _mapMode = layer.$2);
                                        _syncRadarAnimation();
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: _mapMode == layer.$2 ? primary : Colors.transparent,
                                          borderRadius: BorderRadius.circular(7),
                                        ),
                                        child: Text(
                                          layer.$1,
                                          style: const TextStyle(
                                            fontFamily: AppTypography.fontFamily,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        // Center button
                        Positioned(
                          bottom: 10,
                          right: 10,
                          child: IconButton.filled(
                            style: IconButton.styleFrom(backgroundColor: const Color(0xCC0B1220)),
                            tooltip: 'Center on current location',
                            onPressed: () async {
                              await repo.refreshCurrentLocation();
                              if (!_isTest && _mapMode != 'radar') {
                                try {
                                  _mapController.move(
                                    LatLng(repo.deviceLatitude, repo.deviceLongitude),
                                    15.0,
                                  );
                                } catch (_) {}
                              }
                            },
                            icon: const Icon(Icons.my_location_rounded, color: Colors.white, size: 19),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                SectionHeader(
                  title: 'Saved Places (${places.length})',
                  subtitle: 'Automatic sound profile on arrival & restore on departure',
                ),
                if (places.isEmpty)
                  EmptyState(
                    icon: Icons.add_location_alt_outlined,
                    title: 'No saved places yet',
                    message: 'Save your office, campus, library, or home to switch sound modes automatically.',
                    actionLabel: 'Add Place',
                    onAction: () => _openAddPlace(),
                  ),
                    ],
                  ),
                ),
                if (places.isNotEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                    sliver: SliverList.builder(
                      itemCount: places.length,
                      itemBuilder: (context, index) {
                        final place = places[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: PlaceCard(
                            place: place,
                            distanceMeters: repo.distanceTo(place),
                            onToggle: (val) async {
                              if (val && (!repo.hasLocationPermission || !repo.isLocationServiceEnabled)) {
                                await PermissionGuard.checkAndPromptLocation(context, zoneName: place.name);
                              }
                              await repo.toggleLocation(place.id, val);
                            },
                            onEdit: () => _openAddPlace(existing: place),
                            onDelete: () => _confirmDelete(place),
                            onSimulateToggle: () => repo.toggleZoneSimulation(place.id),
                          ),
                        );
                      },
                    ),
                  )
                else
                  const SliverToBoxAdapter(child: SizedBox(height: 96)),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;

  const _StatPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.secondaryBackground(context),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary(context),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 11.5,
              color: AppColors.textSecondary(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _RadarPreviewPainter extends CustomPainter {
  final List<GeofenceLocationItem> places;
  final double pulse;

  _RadarPreviewPainter({required this.places, required this.pulse});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final gridPaint = Paint()
      ..color = const Color(0xFF1E2D45)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 28) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += 28) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final maxR = math.min(size.width, size.height) * 0.45;
    canvas.drawCircle(
      center,
      maxR * pulse,
      Paint()
        ..color = const Color(0xFF2563EB).withValues(alpha: (1 - pulse) * 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    for (int i = 0; i < places.length; i++) {
      final p = places[i];
      final angle = i * (2 * math.pi / (places.isEmpty ? 1 : places.length));
      final pt = Offset(
        center.dx + math.cos(angle) * 58,
        center.dy + math.sin(angle) * 42,
      );
      final color = p.isInside && p.isEnabled ? AppColors.success : const Color(0xFF3B82F6);
      canvas.drawCircle(pt, 22, Paint()..color = color.withValues(alpha: 0.22));
      canvas.drawCircle(
        pt,
        22,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      canvas.drawCircle(pt, 5, Paint()..color = color);
    }

    canvas.drawCircle(center, 7, Paint()..color = const Color(0xFF3B82F6));
    canvas.drawCircle(center, 3, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _RadarPreviewPainter oldDelegate) =>
      oldDelegate.pulse != pulse || oldDelegate.places.length != places.length;
}
