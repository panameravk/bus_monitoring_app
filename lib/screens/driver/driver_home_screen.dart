import 'package:flutter/material.dart';
import '../../data/database_service.dart';
import '../../models/app_user.dart';
import 'driver_bus_selector.dart';
import 'driver_route_selector.dart';
import 'driver_trip_status_card.dart';

class DriverHomeScreen extends StatefulWidget {
  final AppUser user;

  const DriverHomeScreen({
    super.key,
    required this.user,
  });

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  final databaseService = DatabaseService();

  int? selectedRouteId;
  int? selectedBusId;
  bool isTripStarted = false;

  void toggleTripStatus() {
    if (selectedRouteId == null || selectedBusId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Выберите маршрут и автобус'),
        ),
      );
      return;
    }

    setState(() {
      isTripStarted = !isTripStarted;
    });
  }

  @override
  Widget build(BuildContext context) {
    final routes = databaseService.getRoutes();
    final buses = databaseService.getBuses();

    final selectedRoute = selectedRouteId == null
        ? null
        : routes.firstWhere((route) => route.id == selectedRouteId);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Панель водителя'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(18),
        child: ListView(
          children: [
            Text(
              'Водитель: ${widget.user.name}',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 24),

            const Text(
              'Выберите маршрут',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),

            const SizedBox(height: 8),

            DriverRouteSelector(
              routes: routes,
              selectedRouteId: selectedRouteId,
              isTripStarted: isTripStarted,
              onChanged: (value) {
                setState(() {
                  selectedRouteId = value;
                });
              },
            ),

            if (selectedRoute != null) ...[
              const SizedBox(height: 16),
              Card(
                elevation: 2,
                child: ListTile(
                  leading: const Icon(
                    Icons.alt_route,
                    color: Colors.blue,
                  ),
                  title: Text(
                    '${selectedRoute.startPoint} → ${selectedRoute.endPoint}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(selectedRoute.description),
                ),
              ),
            ],

            const SizedBox(height: 24),

            const Text(
              'Выберите автобус',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),

            const SizedBox(height: 8),

            DriverBusSelector(
              buses: buses,
              selectedBusId: selectedBusId,
              isTripStarted: isTripStarted,
              onChanged: (value) {
                setState(() {
                  selectedBusId = value;
                });
              },
            ),

            const SizedBox(height: 24),

            DriverTripStatusCard(
              isTripStarted: isTripStarted,
            ),

            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton.icon(
                onPressed: toggleTripStatus,
                icon: Icon(
                  isTripStarted ? Icons.stop : Icons.play_arrow,
                ),
                label: Text(
                  isTripStarted ? 'Завершить рейс' : 'Начать рейс',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}