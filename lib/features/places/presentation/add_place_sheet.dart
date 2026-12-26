import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../location/data/location_repository.dart';
import '../../time_rules/domain/models/time_schedule.dart';

/// 5-step Add / Edit Place wizard:
/// Step 1: Select location (flutter_map + Photon search + Nominatim fallback + GPS)
/// Step 2: Set place name
/// Step 3: Adjust radius
/// Step 4: Select sound mode
/// Step 5: Review and save
class AddPlaceSheet extends StatefulWidget {
  final LocationRepository locationRepo;
  final GeofenceLocationItem? existingPlace;
  final double? initialLat;
  final double? initialLon;

  const AddPlaceSheet({
    super.key,
    required this.locationRepo,
    this.existingPlace,
    this.initialLat,
    this.initialLon,
  });

  static Future<GeofenceLocationItem?> show(
    BuildContext context, {
    required LocationRepository locationRepo,
    GeofenceLocationItem? existingPlace,
    double? initialLat,
    double? initialLon,
  }) {
    return CommonBottomSheet.show<GeofenceLocationItem>(
      context,
      builder: (_) => AddPlaceSheet(
        locationRepo: locationRepo,
        existingPlace: existingPlace,
        initialLat: initialLat,
        initialLon: initialLon,
      ),
    );
  }

  @override
  State<AddPlaceSheet> createState() => _AddPlaceSheetState();
}

class _AddPlaceSheetState extends State<AddPlaceSheet> {
  int _step = 0; // 0..4
  late double _lat;
  late double _lon;
  late double _radius;
  late SilenceMode _mode;
  late final TextEditingController _nameController;
  late final TextEditingController _addressController;
  late final TextEditingController _searchController;
  final MapController _mapController = MapController();

  String _mapStyle = 'roadmap'; // roadmap, satellite, terrain, osm
  bool _isSearching = false;
  bool _isLocating = false;
  bool _isTest = false;
  List<Map<String, dynamic>> _searchResults = [];

  @override
  void initState() {
    super.initState();
    final existing = widget.existingPlace;
    _lat = existing?.latitude ?? widget.initialLat ?? widget.locationRepo.deviceLatitude;
    _lon = existing?.longitude ?? widget.initialLon ?? widget.locationRepo.deviceLongitude;
    _radius = existing?.radiusMeters ?? 150.0;
    _mode = existing?.silenceMode ?? SilenceMode.silent;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _addressController = TextEditingController(text: existing?.address ?? '');
    _searchController = TextEditingController();
    _isTest = WidgetsBinding.instance.runtimeType.toString().toLowerCase().contains('test');

    if (existing == null && _addressController.text.isEmpty && !_isTest) {
      _reverseGeocode(_lat, _lon);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _searchController.dispose();
    super.dispose();
  }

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

  List<String> get _subdomains => _mapStyle == 'osm' ? const [] : const ['0', '1', '2', '3'];

  Future<void> _reverseGeocode(double lat, double lon) async {
    try {
      final addr = await widget.locationRepo.reverseGeocodeCoordinates(lat, lon);
      if (addr != null && addr.isNotEmpty && mounted) {
        setState(() {
          _addressController.text = addr;
          if (_nameController.text.trim().isEmpty) {
            _nameController.text = addr.split(',').first.trim();
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _performSearch(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      setState(() => _searchResults = []);
      return;
    }
    setState(() => _isSearching = true);

    // 1. Komoot Photon search
    try {
      final uri = Uri.parse(
        'https://photon.komoot.io/api/?q=${Uri.encodeComponent(q)}&limit=6',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final features = data['features'] as List?;
        if (features != null && features.isNotEmpty) {
          final results = features.map<Map<String, dynamic>>((f) {
            final coords = (f['geometry'] as Map<String, dynamic>?)?['coordinates'] as List?;
            final lon = (coords?[0] as num?)?.toDouble() ?? 0.0;
            final lat = (coords?[1] as num?)?.toDouble() ?? 0.0;
            final props = f['properties'] as Map<String, dynamic>? ?? {};
            final name = (props['name'] as String?) ?? q;
            final street = props['street'] as String?;
            final city = (props['city'] as String?) ?? (props['district'] as String?);
            final country = props['country'] as String?;
            final addressParts = [name, street, city, country]
                .where((p) => p != null && p.isNotEmpty)
                .toList();
            return {
              'name': name,
              'address': addressParts.join(', '),
              'latitude': lat,
              'longitude': lon,
            };
          }).where((r) => r['latitude'] != 0.0 && r['longitude'] != 0.0).toList();

          if (results.isNotEmpty && mounted) {
            setState(() {
              _searchResults = results;
              _isSearching = false;
            });
            return;
          }
        }
      }
    } catch (_) {}

    // 2. OpenStreetMap Nominatim fallback
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(q)}&format=json&limit=5&addressdetails=1',
      );
      final res = await http.get(
        uri,
        headers: {'User-Agent': 'QuiteTime-AndroidApp/1.0 (contact@quitetime.app)'},
      ).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final List<dynamic> data = jsonDecode(res.body);
        if (mounted) {
          setState(() {
            _searchResults = data.map((item) {
              return {
                'name': (item['name'] ??
                        item['display_name']?.toString().split(',').first ??
                        q)
                    .toString(),
                'address': (item['display_name'] ?? '').toString(),
                'latitude': double.tryParse(item['lat']?.toString() ?? '0') ?? 0.0,
                'longitude': double.tryParse(item['lon']?.toString() ?? '0') ?? 0.0,
              };
            }).where((r) => (r['latitude'] as double) != 0.0).toList();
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

  Future<void> _useCurrentGps() async {
    setState(() => _isLocating = true);
    final loc = await widget.locationRepo.refreshCurrentLocation();
    if (!mounted) return;
    setState(() => _isLocating = false);
    if (loc != null) {
      final lat = loc['latitude'] ?? _lat;
      final lon = loc['longitude'] ?? _lon;
      setState(() {
        _lat = lat;
        _lon = lon;
      });
      if (!_isTest) {
        try {
          _mapController.move(LatLng(lat, lon), 16.0);
        } catch (_) {}
      }
      _reverseGeocode(lat, lon);
    }
  }

  Future<void> _savePlace() async {
    final name = _nameController.text.trim().isEmpty ? 'Quiet Place' : _nameController.text.trim();
    final address = _addressController.text.trim().isEmpty
        ? '${_lat.toStringAsFixed(4)}, ${_lon.toStringAsFixed(4)}'
        : _addressController.text.trim();

    final existing = widget.existingPlace;
    final place = GeofenceLocationItem(
      id: existing?.id ?? 'place_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      address: address,
      latitude: _lat,
      longitude: _lon,
      radiusMeters: _radius,
      silenceMode: _mode,
      isInside: existing?.isInside ?? false,
      isEnabled: existing?.isEnabled ?? true,
    );

    if (existing != null) {
      await widget.locationRepo.updateLocation(place);
    } else {
      await widget.locationRepo.addLocation(place);
    }
    if (mounted) Navigator.of(context).pop(place);
  }

  @override
  Widget build(BuildContext context) {
    final titles = [
      'Select location',
      'Set place name',
      'Adjust radius',
      'Select sound mode',
      'Review and save',
    ];
    final primary = AppColors.primary(context);

    return CommonBottomSheet(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Step header & progress
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'STEP ${_step + 1} OF 5',
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      titles[_step],
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (_step + 1) / 5.0,
              minHeight: 4,
              backgroundColor: AppColors.secondaryBackground(context),
              valueColor: AlwaysStoppedAnimation<Color>(primary),
            ),
          ),
          const SizedBox(height: 16),

          // Step body
          Flexible(
            child: SingleChildScrollView(
              child: switch (_step) {
                0 => _buildStepSelectLocation(context),
                1 => _buildStepPlaceName(context),
                2 => _buildStepRadius(context),
                3 => _buildStepSoundMode(context),
                _ => _buildStepReview(context),
              },
            ),
          ),

          const SizedBox(height: 16),
          Row(
            children: [
              if (_step > 0) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _step--),
                    child: const Text('Back'),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: () {
                    if (_step < 4) {
                      setState(() => _step++);
                    } else {
                      _savePlace();
                    }
                  },
                  icon: Icon(_step < 4 ? Icons.arrow_forward_rounded : Icons.check_rounded, size: 18),
                  label: Text(
                    _step < 4
                        ? 'Continue'
                        : (widget.existingPlace != null ? 'Update Place' : 'Save Place'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepSelectLocation(BuildContext context) {
    final primary = AppColors.primary(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _searchController,
          textInputAction: TextInputAction.search,
          onSubmitted: _performSearch,
          decoration: InputDecoration(
            hintText: 'Search address, city, or landmark...',
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            suffixIcon: _isSearching
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : IconButton(
                    icon: const Icon(Icons.arrow_forward_rounded, size: 19),
                    onPressed: () => _performSearch(_searchController.text),
                  ),
          ),
        ),
        if (_searchResults.isNotEmpty) ...[
          const SizedBox(height: 6),
          Container(
            constraints: const BoxConstraints(maxHeight: 150),
            decoration: BoxDecoration(
              color: AppColors.secondaryBackground(context),
              borderRadius: BorderRadius.circular(Spacing.radiusSm),
              border: Border.all(color: AppColors.divider(context)),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: _searchResults.length,
              separatorBuilder: (_, _) => Divider(height: 1, color: AppColors.divider(context)),
              itemBuilder: (_, idx) {
                final r = _searchResults[idx];
                return ListTile(
                  dense: true,
                  leading: Icon(Icons.location_on_outlined, color: primary, size: 18),
                  title: Text(r['name'] as String, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(r['address'] as String, maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () {
                    final lat = r['latitude'] as double;
                    final lon = r['longitude'] as double;
                    setState(() {
                      _lat = lat;
                      _lon = lon;
                      _nameController.text = r['name'] as String;
                      _addressController.text = r['address'] as String;
                      _searchController.text = r['name'] as String;
                      _searchResults = [];
                    });
                    if (!_isTest) {
                      try {
                        _mapController.move(LatLng(lat, lon), 16.0);
                      } catch (_) {}
                    }
                  },
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 10),
        SizedBox(
          height: 230,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Spacing.radiusLg),
            child: Stack(
              children: [
                if (!_isTest)
                  FlutterMap(
                    key: ValueKey(_mapStyle),
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: LatLng(_lat, _lon),
                      initialZoom: 15.5,
                      onTap: (_, point) {
                        setState(() {
                          _lat = point.latitude;
                          _lon = point.longitude;
                        });
                        _reverseGeocode(_lat, _lon);
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: _tileUrl,
                        subdomains: _subdomains,
                        userAgentPackageName: 'com.example.silencesync',
                      ),
                      CircleLayer(
                        circles: [
                          CircleMarker(
                            point: LatLng(_lat, _lon),
                            radius: _radius,
                            useRadiusInMeter: true,
                            color: primary.withValues(alpha: 0.18),
                            borderColor: primary,
                            borderStrokeWidth: 2,
                          ),
                        ],
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: LatLng(_lat, _lon),
                            width: 40,
                            height: 40,
                            child: const Icon(Icons.location_on_rounded, color: AppColors.error, size: 38),
                          ),
                        ],
                      ),
                    ],
                  )
                else
                  Container(
                    color: AppColors.darkCard,
                    alignment: Alignment.center,
                    child: Text(
                      'Map Preview (${_lat.toStringAsFixed(4)}, ${_lon.toStringAsFixed(4)})',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: const Color(0xCC0B1220),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final e in [
                          ('Map', 'roadmap'),
                          ('Sat', 'satellite'),
                          ('Ter', 'terrain'),
                          ('OSM', 'osm'),
                        ])
                          InkWell(
                            onTap: () => setState(() => _mapStyle = e.$2),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                              decoration: BoxDecoration(
                                color: _mapStyle == e.$2 ? primary : Colors.transparent,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                e.$1,
                                style: const TextStyle(
                                  fontSize: 10.5,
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
                Positioned(
                  bottom: 8,
                  right: 8,
                  child: IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: const Color(0xCC0B1220)),
                    onPressed: _isLocating ? null : _useCurrentGps,
                    icon: Icon(
                      _isLocating ? Icons.hourglass_top_rounded : Icons.my_location_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Tap the map to move the pin · ${_lat.toStringAsFixed(4)}, ${_lon.toStringAsFixed(4)}',
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 12,
            color: AppColors.textSecondary(context),
          ),
        ),
      ],
    );
  }

  Widget _buildStepPlaceName(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CommonTextField(
          controller: _nameController,
          label: 'Place Name',
          hintText: 'e.g. Office, Library, Campus, Home',
          prefixIcon: const Icon(Icons.label_outline_rounded),
        ),
        const SizedBox(height: 12),
        CommonTextField(
          controller: _addressController,
          label: 'Address (optional)',
          hintText: 'Street or neighborhood',
          prefixIcon: const Icon(Icons.place_outlined),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: ['Office', 'College', 'Library', 'Gym', 'Hospital', 'Home'].map((preset) {
            return ActionChip(
              label: Text(preset),
              onPressed: () => setState(() => _nameController.text = preset),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildStepRadius(BuildContext context) {
    final primary = AppColors.primary(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(Spacing.radiusMd),
            ),
            child: Text(
              '${_radius.toInt()} meters',
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: primary,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Slider(
          value: _radius.clamp(50.0, 1000.0),
          min: 50.0,
          max: 1000.0,
          divisions: 19,
          label: '${_radius.toInt()} m',
          onChanged: (val) => setState(() => _radius = val),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [50, 100, 150, 300, 500, 1000].map((r) {
            final selected = _radius.round() == r;
            return ChoiceChip(
              label: Text('${r}m'),
              selected: selected,
              onSelected: (_) => setState(() => _radius = r.toDouble()),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        Text(
          'Your phone switches automatically when you enter this boundary and restores when you leave.',
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 12.5,
            color: AppColors.textSecondary(context),
          ),
        ),
      ],
    );
  }

  Widget _buildStepSoundMode(BuildContext context) {
    final modes = [
      SilenceMode.silent,
      SilenceMode.vibrate,
      SilenceMode.dnd,
      SilenceMode.normal,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...modes.map((m) {
          final selected = _mode == m;
          final color = AppColors.forSoundModeCode(m.code);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(Spacing.radiusLg),
              onTap: () => setState(() => _mode = m),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: selected ? color.withValues(alpha: 0.12) : AppColors.secondaryBackground(context),
                  borderRadius: BorderRadius.circular(Spacing.radiusLg),
                  border: Border.all(
                    color: selected ? color : AppColors.divider(context),
                    width: selected ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(m.icon, color: color, size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.label,
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                              color: AppColors.textPrimary(context),
                            ),
                          ),
                          Text(
                            m.description,
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 12,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                      color: selected ? color : AppColors.textMuted(context),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 6),
        Text(
          'On exit: Sound returns to Normal unless another active routine or meeting applies.',
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 12,
            color: AppColors.textSecondary(context),
          ),
        ),
      ],
    );
  }

  Widget _buildStepReview(BuildContext context) {
    final name = _nameController.text.trim().isEmpty ? 'Quiet Place' : _nameController.text.trim();
    final address = _addressController.text.trim().isEmpty
        ? '${_lat.toStringAsFixed(4)}, ${_lon.toStringAsFixed(4)}'
        : _addressController.text.trim();

    return AppSurfaceCard(
      child: Column(
        children: [
          _ReviewRow(label: 'Place name', value: name),
          Divider(height: 18, color: AppColors.divider(context)),
          _ReviewRow(label: 'Address', value: address),
          Divider(height: 18, color: AppColors.divider(context)),
          _ReviewRow(label: 'Radius', value: '${_radius.toInt()} meters'),
          Divider(height: 18, color: AppColors.divider(context)),
          _ReviewRow(label: 'On enter', value: _mode.label),
          Divider(height: 18, color: AppColors.divider(context)),
          const _ReviewRow(label: 'On exit', value: 'Restore sound automatically'),
        ],
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  final String label;
  final String value;

  const _ReviewRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 12.5,
              color: AppColors.textSecondary(context),
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary(context),
            ),
          ),
        ),
      ],
    );
  }
}
