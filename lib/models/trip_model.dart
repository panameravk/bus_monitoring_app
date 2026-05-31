class TripModel {
  final int id;
  final int driverId;
  final int busId;
  final int routeId;
  final DateTime startTime;
  final DateTime? endTime;
  final String status;

  const TripModel({
    required this.id,
    required this.driverId,
    required this.busId,
    required this.routeId,
    required this.startTime,
    this.endTime,
    required this.status,
  });
}