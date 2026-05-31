import 'package:flutter/material.dart';
import '../models/bus_model.dart';

class BusCard extends StatelessWidget {
  final BusModel bus;

  const BusCard({
    super.key,
    required this.bus,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: const Icon(
          Icons.directions_bus,
          color: Colors.blue,
        ),
        title: Text(
          'Автобус №${bus.number}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          '${bus.model}\nСтатус: ${bus.status}',
        ),
      ),
    );
  }
}