import '../../models/monitoring_bus_model.dart';
import '../firebase/firebase_bus_service.dart';

class BusRepository {
  final FirebaseBusService _busService;

  BusRepository({
    FirebaseBusService? busService,
  }) : _busService = busService ?? FirebaseBusService();

  Future<void> uploadInitialBuses(List<MonitoringBusModel> buses) {
    return _busService.uploadBuses(buses);
  }

  Future<List<Map<String, dynamic>>> getBuses() {
    return _busService.getBuses();
  }

  Stream<List<Map<String, dynamic>>> watchBuses() {
    return _busService.watchBuses();
  }

  Future<List<Map<String, dynamic>>> getStopsByBusId(String busId) {
    return _busService.getStopsByBusId(busId);
  }
}