import '../firebase/firebase_location_service.dart';

class LocationRepository {
  final FirebaseLocationService _locationService;

  LocationRepository({
    FirebaseLocationService? locationService,
  }) : _locationService = locationService ?? FirebaseLocationService();

  Future<void> startDriverShift({
    required String busNumber,
    required String routeNumber,
    required double latitude,
    required double longitude,
    required String driverId,
  }) {
    return _locationService.startDriverShift(
      busNumber: busNumber,
      routeNumber: routeNumber,
      latitude: latitude,
      longitude: longitude,
      driverId: driverId,
    );
  }

  Stream<List<Map<String, dynamic>>> watchActiveBusLocations() {
    return _locationService.watchActiveBusLocations();
  }

  Future<void> stopDriverShift({
    required String busNumber,
  }) {
    return _locationService.stopDriverShift(
      busNumber: busNumber,
    );
  }
}