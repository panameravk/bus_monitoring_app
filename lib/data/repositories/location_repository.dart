import '../../models/bus_location_model.dart';
import '../firebase/firebase_location_service.dart';

class LocationRepository {
  final FirebaseLocationService _locationService;

  LocationRepository({FirebaseLocationService? locationService})
      : _locationService = locationService ?? FirebaseLocationService();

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

  Future<void> updateBusLocation({
    required String busNumber,
    required String routeNumber,
    required double latitude,
    required double longitude,
    required String driverId,
  }) {
    return _locationService.updateBusLocation(
      busNumber: busNumber,
      routeNumber: routeNumber,
      latitude: latitude,
      longitude: longitude,
      driverId: driverId,
    );
  }

  Stream<List<BusLocationModel>> watchActiveBusLocations() {
    return _locationService.watchActiveBusLocations();
  }

  Future<void> stopDriverShift({
    required String busNumber,
    required String driverId,
  }) {
    return _locationService.stopDriverShift(
      busNumber: busNumber,
      driverId: driverId,
    );
  }
}
