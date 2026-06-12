import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

class BusLocationModel {
  final String busNumber;
  final String routeNumber;
  final String driverId;
  final double latitude;
  final double longitude;
  final DateTime? updatedAt;

  const BusLocationModel({
    required this.busNumber,
    required this.routeNumber,
    required this.driverId,
    required this.latitude,
    required this.longitude,
    this.updatedAt,
  });

  LatLng get position => LatLng(latitude, longitude);

  factory BusLocationModel.fromMap(
      String documentId,
      Map<String, dynamic> data,
      ) {
    final rawUpdatedAt = data['updatedAt'];

    return BusLocationModel(
      busNumber: data['busNumber'] as String? ?? documentId,
      routeNumber: data['routeNumber'] as String? ?? '',
      driverId: data['driverId'] as String? ?? '',
      latitude: (data['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (data['longitude'] as num?)?.toDouble() ?? 0,
      updatedAt: rawUpdatedAt is Timestamp ? rawUpdatedAt.toDate() : null,
    );
  }
}
