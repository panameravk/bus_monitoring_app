import 'package:flutter/material.dart';
import '../../models/bus_model.dart';

class DriverBusSelector extends StatelessWidget {
  final List<BusModel> buses;
  final int? selectedBusId;
  final bool isTripStarted;
  final ValueChanged<int?> onChanged;

  const DriverBusSelector({
    super.key,
    required this.buses,
    required this.selectedBusId,
    required this.isTripStarted,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final selectedBus = selectedBusId == null
        ? null
        : buses.firstWhere((bus) => bus.id == selectedBusId);

    return PopupMenuButton<int>(
      enabled: !isTripStarted,
      constraints: const BoxConstraints(
        minWidth: 320,
        maxWidth: 320,
      ),
      position: PopupMenuPosition.under,
      onSelected: onChanged,
      itemBuilder: (_) {
        return buses.map((bus) {
          return PopupMenuItem<int>(
            value: bus.id,
            child: Center(
              child: Text('Автобус №${bus.number}'),
            ),
          );
        }).toList();
      },
      child: Container(
        width: double.infinity,
        height: 58,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.blue),
          borderRadius: BorderRadius.circular(14),
          color: Colors.white,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                selectedBus == null
                    ? 'Автобус не выбран'
                    : 'Автобус №${selectedBus.number}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.blue,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Icon(Icons.arrow_drop_down, color: Colors.blue),
          ],
        ),
      ),
    );
  }
}