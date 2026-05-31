class BusRouteModel {
  final int id;
  final String number;
  final String startPoint;
  final String endPoint;
  final String description;

  const BusRouteModel({
    required this.id,
    required this.number,
    required this.startPoint,
    required this.endPoint,
    required this.description,
  });
}