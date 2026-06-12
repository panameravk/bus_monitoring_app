import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_polyline_algorithm/google_polyline_algorithm.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class RouterService {
  static const String _baseUrl =
      'https://router.project-osrm.org/route/v1/driving';
  static const Duration _requestTimeout = Duration(seconds: 15);

  Future<List<LatLng>> getRoute(List<LatLng> waypoints) async {
    if (waypoints.length < 2) return waypoints;

    final coordinates = waypoints
        .map((point) => '${point.longitude},${point.latitude}')
        .join(';');
    final url = Uri.parse(
      '$_baseUrl/$coordinates?overview=full&geometries=polyline',
    );

    try {
      final response = await http.get(url).timeout(_requestTimeout);

      if (response.statusCode != 200) {
        debugPrint('OSRM error: ${response.statusCode} ${response.body}');
        return waypoints;
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final routes = data['routes'] as List<dynamic>?;

      if (routes == null || routes.isEmpty) return waypoints;

      final firstRoute = routes.first as Map<String, dynamic>;
      final encodedPolyline = firstRoute['geometry'] as String?;

      if (encodedPolyline == null || encodedPolyline.isEmpty) {
        return waypoints;
      }

      final decodedCoordinates = decodePolyline(encodedPolyline);

      return decodedCoordinates
          .map(
            (coordinate) => LatLng(
          coordinate[0].toDouble(),
          coordinate[1].toDouble(),
        ),
      )
          .toList();
    } on TimeoutException {
      debugPrint('OSRM timeout: маршрут не получен за 15 секунд');
      return waypoints;
    } catch (error) {
      debugPrint('Ошибка при получении маршрута: $error');
      return waypoints;
    }
  }
}
