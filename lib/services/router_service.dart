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
    final preparedWaypoints = _removeAlmostDuplicatePoints(waypoints);

    if (preparedWaypoints.length < 2) return preparedWaypoints;

    final fullRoute = await _requestRoute(preparedWaypoints);
    if (fullRoute.length > preparedWaypoints.length) {
      return fullRoute;
    }

    return _buildSegmentedRoute(preparedWaypoints);
  }

  Future<List<LatLng>> _buildSegmentedRoute(List<LatLng> waypoints) async {
    final result = <LatLng>[];

    for (int i = 0; i < waypoints.length - 1; i++) {
      final segmentStart = waypoints[i];
      final segmentEnd = waypoints[i + 1];
      final segment = await _requestRoute([segmentStart, segmentEnd]);
      final points = segment.length > 2 ? segment : [segmentStart, segmentEnd];

      if (result.isEmpty) {
        result.addAll(points);
      } else {
        result.addAll(points.skip(1));
      }
    }

    return result.length > waypoints.length ? result : waypoints;
  }

  Future<List<LatLng>> _requestRoute(List<LatLng> waypoints) async {
    if (waypoints.length < 2) return waypoints;

    final coordinates = waypoints
        .map((point) => '${point.longitude},${point.latitude}')
        .join(';');

    final url = Uri.parse(
      '$_baseUrl/$coordinates?overview=full&geometries=polyline&steps=false&alternatives=false',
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

      final decodedPoints = decodedCoordinates
          .map(
            (coordinate) => LatLng(
          coordinate[0].toDouble(),
          coordinate[1].toDouble(),
        ),
      )
          .toList();

      return decodedPoints.length >= 2 ? decodedPoints : waypoints;
    } on TimeoutException {
      debugPrint('OSRM timeout: маршрут не получен за 15 секунд');
      return waypoints;
    } catch (error) {
      debugPrint('Ошибка при получении маршрута: $error');
      return waypoints;
    }
  }

  List<LatLng> _removeAlmostDuplicatePoints(List<LatLng> points) {
    if (points.length < 2) return points;

    final result = <LatLng>[];
    final distance = const Distance();

    for (final point in points) {
      if (result.isEmpty) {
        result.add(point);
        continue;
      }

      final distanceFromPrevious = distance.as(
        LengthUnit.Meter,
        result.last,
        point,
      );

      if (distanceFromPrevious >= 8) {
        result.add(point);
      }
    }

    return result;
  }
}
