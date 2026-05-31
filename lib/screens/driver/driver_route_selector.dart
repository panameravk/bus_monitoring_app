import 'package:flutter/material.dart';
import '../../models/bus_route_model.dart';

class DriverRouteSelector extends StatelessWidget {
  final List<BusRouteModel> routes;
  final int? selectedRouteId;
  final bool isTripStarted;
  final ValueChanged<int?> onChanged;

  const DriverRouteSelector({
    super.key,
    required this.routes,
    required this.selectedRouteId,
    required this.isTripStarted,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final selectedRoute = selectedRouteId == null
        ? null
        : routes.firstWhere((route) => route.id == selectedRouteId);

    return _SelectorBox(
      title: selectedRoute == null
          ? 'Маршрут не выбран'
          : 'Маршрут №${selectedRoute.number}',
      enabled: !isTripStarted,
      items: routes
          .map(
            (route) => PopupMenuItem<int>(
          value: route.id,
          child: Center(child: Text('Маршрут №${route.number}')),
        ),
      )
          .toList(),
      onSelected: onChanged,
    );
  }
}

class _SelectorBox extends StatelessWidget {
  final String title;
  final bool enabled;
  final List<PopupMenuItem<int>> items;
  final ValueChanged<int?> onSelected;

  const _SelectorBox({
    required this.title,
    required this.enabled,
    required this.items,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<int>(
      enabled: enabled,
      constraints: const BoxConstraints(
        minWidth: 320,
        maxWidth: 320,
      ),
      position: PopupMenuPosition.under,
      onSelected: onSelected,
      itemBuilder: (_) => items,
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
                title,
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