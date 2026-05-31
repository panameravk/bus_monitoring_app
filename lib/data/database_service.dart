import '../models/app_user.dart';
import '../models/bus_model.dart';
import '../models/bus_route_model.dart';
import '../models/stop_model.dart';
import '../models/bus_location_model.dart';
import 'mock_data.dart';

class DatabaseService {
  AppUser? login(String email, String password) {
    try {
      return MockData.users.firstWhere(
            (user) => user.email == email && user.password == password,
      );
    } catch (e) {
      return null;
    }
  }

  List<BusRouteModel> getRoutes() {
    return MockData.routes;
  }

  List<BusModel> getBuses() {
    return MockData.buses;
  }

  List<StopModel> getStops() {
    return MockData.stops;
  }

  List<StopModel> getStopsByRouteId(int routeId) {
    return MockData.stops
        .where((stop) => stop.routeId == routeId)
        .toList();
  }

  List<BusModel> getBusesByRouteId(int routeId) {
    return MockData.buses
        .where((bus) => bus.routeId == routeId)
        .toList();
  }

  BusLocationModel? getBusLocationByBusId(int busId) {
    try {
      return MockData.busLocations.firstWhere(
            (location) => location.busId == busId,
      );
    } catch (e) {
      return null;
    }
  }
}