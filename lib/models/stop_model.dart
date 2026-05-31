class StopModel {
  final int id;
  final String name;
  final int routeId;
  final double latitude;
  final double longitude;

  const StopModel({
    required this.id,
    required this.name,
    required this.routeId,
    required this.latitude,
    required this.longitude,
  });
}