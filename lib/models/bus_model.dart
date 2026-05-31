class BusModel {
  final int id;
  final String number;
  final String model;
  final int routeId;
  final String status;

  const BusModel({
    required this.id,
    required this.number,
    required this.model,
    required this.routeId,
    required this.status,
  });
}