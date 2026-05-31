class BusLocationModel {
  final int id;
  final int busId;
  final double latitude;
  final double longitude;
  final DateTime updatedAt;

  const BusLocationModel({
    required this.id,
    required this.busId,
    required this.latitude,
    required this.longitude,
    required this.updatedAt,
  });
}