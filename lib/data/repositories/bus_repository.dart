import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../models/monitoring_bus_model.dart';
import '../../models/monitoring_stop_model.dart';
import '../firebase/firebase_bus_service.dart';
import '../mock_data.dart';

class BusRepository {
  final FirebaseBusService _busService;

  BusRepository({FirebaseBusService? busService})
      : _busService = busService ?? FirebaseBusService();

  Stream<List<Map<String, dynamic>>> watchBuses() {
    return _busService.watchBuses();
  }

  Future<List<MonitoringBusModel>> getMonitoringBuses() async {
    final busMaps = await _busService.getBuses();

    final buses = await Future.wait(
      busMaps.map(_mapMonitoringBus),
    );

    return buses.whereType<MonitoringBusModel>().toList();
  }

  Future<MonitoringBusModel?> _mapMonitoringBus(
      Map<String, dynamic> busMap,
      ) async {
    final documentId = busMap['id'] as String? ?? '';
    final busNumber = busMap['busNumber'] as String? ?? documentId;
    final routeNumber = busMap['routeNumber'] as String? ?? busNumber;
    final routeName = busMap['routeName'] as String? ?? '';
    final category = busMap['category'] as String? ?? 'regular';

    if (busNumber.isEmpty) return null;

    final template = MockData.getMonitoringBusTemplateByRouteNumber(routeNumber);

    if (template != null) {
      return template.copyForBus(
        busNumber: busNumber,
        routeNumber: routeNumber,
        routeName: routeName.isEmpty ? template.routeName : routeName,
        category: category,
        color: _getBusColorByCategory(category),
      );
    }

    final stopMaps = await _busService.getStopsByBusId(busNumber);
    final stops = stopMaps
        .map(
          (stopMap) => MonitoringStopModel(
        name: stopMap['name'] as String? ?? 'Остановка',
        position: LatLng(
          (stopMap['latitude'] as num).toDouble(),
          (stopMap['longitude'] as num).toDouble(),
        ),
      ),
    )
        .toList();

    if (stops.length < 2) return null;

    return MonitoringBusModel(
      busNumber: busNumber,
      routeNumber: routeNumber,
      routeName: routeName,
      category: category,
      color: _getBusColorByCategory(category),
      routePoints: stops.map((stop) => stop.position).toList(),
      stops: stops,
      isReturnDirection: busMap['isReturnDirection'] as bool? ?? false,
    );
  }

  Color _getBusColorByCategory(String category) {
    switch (category) {
      case 'suburban':
        return Colors.orange;
      case 'night':
        return Colors.deepOrange;
      case 'regular':
      default:
        return Colors.blue;
    }
  }
}
