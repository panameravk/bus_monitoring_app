import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:google_polyline_algorithm/google_polyline_algorithm.dart';
import 'package:flutter/foundation.dart';

class RouterService {
  // Используем HTTPS, так как HTTP блокируется Android по умолчанию
  static const String _baseUrl = 'https://router.project-osrm.org/route/v1/driving';

  Future<List<LatLng>> getRoute(List<LatLng> waypoints) async {
    if (waypoints.length < 2) return waypoints;

    // Формируем строку координат: lng,lat;lng,lat
    final String coords = waypoints
        .map((point) => '${point.longitude},${point.latitude}')
        .join(';');

    final url = Uri.parse('$_baseUrl/$coords?overview=full&geometries=polyline');

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['routes'] != null && data['routes'].isNotEmpty) {
          final String encodedPolyline = data['routes'][0]['geometry'];

          // Декодируем сжатую линию в список координат [lat, lng]
          final List<List<num>> decodedCoords = decodePolyline(encodedPolyline);

          return decodedCoords
              .map((c) => LatLng(c[0].toDouble(), c[1].toDouble()))
              .toList();
        }
      } else {
        debugPrint('OSRM error: ${response.statusCode} ${response.body}');
      }
    } catch (e) {
      debugPrint('Ошибка при получении маршрута: $e');
    }
    return waypoints; // Возвращаем исходные точки в случае ошибки
  }
}
