import 'package:flutter/material.dart';

class DriverTripStatusCard extends StatelessWidget {
  final bool isTripStarted;

  const DriverTripStatusCard({
    super.key,
    required this.isTripStarted,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(
          isTripStarted ? Icons.play_circle : Icons.pause_circle,
          color: isTripStarted ? Colors.green : Colors.orange,
        ),
        title: Text(
          isTripStarted ? 'Рейс активен' : 'Рейс не начат',
        ),
        subtitle: Text(
          isTripStarted
              ? 'Координаты автобуса передаются в систему'
              : 'Выберите автобус и маршрут для начала рейса',
        ),
      ),
    );
  }
}