import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silencesync/features/location/data/location_repository.dart';
import 'package:silencesync/features/time_rules/domain/models/time_schedule.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Location & Automatic Place Silencing Tests', () {
    test('computes Haversine distance correctly between GPS coordinates', () {
      // Distance between (37.7749, -122.4194) and (37.7749, -122.4194) should be 0m
      final dist0 = LocationRepository.calculateDistanceMeters(37.7749, -122.4194, 37.7749, -122.4194);
      expect(dist0, closeTo(0, 0.5));

      // Distance for ~111km (approx 1 degree latitude)
      final dist1Deg = LocationRepository.calculateDistanceMeters(0.0, 0.0, 1.0, 0.0);
      expect(dist1Deg, closeTo(111195, 2000));

      // Distance between two points in San Francisco (~1.2 km)
      final sfDist = LocationRepository.calculateDistanceMeters(37.7749, -122.4194, 37.7849, -122.4094);
      expect(sfDist, greaterThan(1000));
      expect(sfDist, lessThan(2000));
    });

    test('adds and persists saved place with geofence radius', () async {
      final repo = LocationRepository();
      await repo.initialize();

      const newPlace = GeofenceLocationItem(
        id: 'test_library',
        name: 'Engineering Research Library',
        address: 'Building 4, Room 201',
        latitude: 37.7750,
        longitude: -122.4195,
        radiusMeters: 100,
        silenceMode: SilenceMode.silent,
        isInside: false,
        isEnabled: true,
      );

      await repo.addLocation(newPlace);

      final found = repo.locations.firstWhere((l) => l.id == 'test_library');
      expect(found.name, equals('Engineering Research Library'));
      expect(found.radiusMeters, equals(100));
      expect(found.silenceMode, equals(SilenceMode.silent));
    });

    test('automatically sets isInside to true when coordinates enter place perimeter and false when exiting', () async {
      final repo = LocationRepository();
      await repo.initialize();

      const quietPlace = GeofenceLocationItem(
        id: 'quiet_zone_lab',
        name: 'Robotics Laboratory',
        address: 'Tech Wing Lab B',
        latitude: 37.7750,
        longitude: -122.4195,
        radiusMeters: 100,
        silenceMode: SilenceMode.silent,
        isInside: false,
        isEnabled: true,
      );
      await repo.addLocation(quietPlace);

      // 1. Device is directly at the lab coordinates (distance ~ 0m <= 100m)
      await repo.checkGeofencesAgainstCoordinates(37.7750, -122.4195);

      final insideState = repo.locations.firstWhere((l) => l.id == 'quiet_zone_lab');
      expect(insideState.isInside, isTrue);

      // 2. Device moves 5km away from the lab coordinates
      await repo.checkGeofencesAgainstCoordinates(37.8200, -122.4195);

      final outsideState = repo.locations.firstWhere((l) => l.id == 'quiet_zone_lab');
      expect(outsideState.isInside, isFalse);
    });

    test('respects auto-geofence toggle state', () async {
      final repo = LocationRepository();
      await repo.initialize();

      repo.setAutoGeofenceActive(false);
      expect(repo.isAutoGeofenceActive, isFalse);

      repo.setAutoGeofenceActive(true);
      expect(repo.isAutoGeofenceActive, isTrue);
    });
  });
}
