import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../models/monitoring_bus_model.dart';
import '../../models/monitoring_stop_model.dart';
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

  Future<List<MonitoringBusModel>> getMonitoringBuses() async {
    final busMaps = await _busService.getBuses();
    final monitoringBuses = <MonitoringBusModel>[];

    for (final busMap in busMaps) {
      final busId = busMap['busNumber'] as String? ?? busMap['id'] as String;

      final stopMaps = await _busService.getStopsByBusId(busId);

      final stops = stopMaps.map((stopMap) {
        return MonitoringStopModel(
          name: stopMap['name'] as String? ?? 'Остановка',
          position: LatLng(
            (stopMap['latitude'] as num).toDouble(),
            (stopMap['longitude'] as num).toDouble(),
          ),
        );
      }).toList();

      final routePoints = stops.map((stop) => stop.position).toList();

      if (routePoints.length < 2) {
        continue;
      }

      final category = busMap['category'] as String? ?? 'regular';

      monitoringBuses.add(
        MonitoringBusModel(
          busNumber: busMap['busNumber'] as String? ?? busId,
          routeNumber: busMap['routeNumber'] as String? ?? busId,
          routeName: busMap['routeName'] as String? ?? '',
          category: category,
          color: _getBusColorByCategory(category),
          routePoints: routePoints,
          stops: stops,
          technicalStatus:
          busMap['technicalStatus'] as String? ?? 'Исправен',
          isReturnDirection:
          busMap['isReturnDirection'] as bool? ?? false,
        ),
      );
    }

    return monitoringBuses;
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