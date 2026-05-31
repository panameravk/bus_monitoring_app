import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../data/mock_data.dart';
import '../../models/monitoring_bus_model.dart';

class MonitoringScreen extends StatefulWidget {
  const MonitoringScreen({super.key});

  @override
  State<MonitoringScreen> createState() => _MonitoringScreenState();
}

class _MonitoringScreenState extends State<MonitoringScreen> {
  final MapController mapController = MapController();
  final TextEditingController searchController = TextEditingController();

  Timer? timer;

  late final List<MonitoringBusModel> buses;
  MonitoringBusModel? selectedBus;

  String searchQuery = '';
  bool isFollowingBus = true;

  @override
  void initState() {
    super.initState();

    buses = MockData.monitoringBuses.map((bus) => bus.copy()).toList();
    selectedBus = buses.first;

    timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      setState(() {
        for (final bus in buses) {
          bus.moveSmooth();
        }
      });

      followSelectedBus();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    searchController.dispose();
    super.dispose();
  }

  void followSelectedBus() {
    if (!isFollowingBus) return;
    if (selectedBus == null) return;

    mapController.move(
      selectedBus!.currentPosition,
      mapController.camera.zoom,
    );
  }

  void selectBus(MonitoringBusModel bus) {
    setState(() {
      selectedBus = bus;
      isFollowingBus = true;
    });

    mapController.move(
      bus.currentPosition,
      14.5,
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = searchQuery.trim().toLowerCase();

    final filteredBuses = buses.where((bus) {
      if (query.isEmpty) return true;

      return bus.busNumber.toLowerCase().contains(query) ||
          bus.routeNumber.toLowerCase().contains(query) ||
          bus.routeName.toLowerCase().contains(query);
    }).toList();

    final MonitoringBusModel? currentSelectedBus;

    if (filteredBuses.isEmpty) {
      currentSelectedBus = null;
    } else if (selectedBus != null && filteredBuses.contains(selectedBus)) {
      currentSelectedBus = selectedBus;
    } else {
      currentSelectedBus = filteredBuses.first;
      selectedBus = currentSelectedBus;
    }

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: mapController,
            options: MapOptions(
              initialCenter:
              selectedBus?.currentPosition ?? const LatLng(60.0100, 30.3000),
              initialZoom: 13,
              onPositionChanged: (position, hasGesture) {
                if (hasGesture && isFollowingBus) {
                  setState(() {
                    isFollowingBus = false;
                  });
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.bus_monitoring_app',
              ),

              PolylineLayer(
                polylines: filteredBuses.map((bus) {
                  final isSelected = selectedBus == bus;

                  return Polyline(
                    points: bus.routePoints,
                    strokeWidth: isSelected ? 7 : 4,
                    color: bus.color.withValues(
                      alpha: isSelected ? 0.85 : 0.28,
                    ),
                  );
                }).toList(),
              ),

              MarkerLayer(
                markers: filteredBuses.map((bus) {
                  final isSelected = selectedBus == bus;

                  return Marker(
                    point: bus.currentPosition,
                    width: 56,
                    height: 56,
                    alignment: Alignment.center,
                    child: GestureDetector(
                      onTap: () => selectBus(bus),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        width: isSelected ? 54 : 46,
                        height: isSelected ? 54 : 46,
                        decoration: BoxDecoration(
                          color: bus.color,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white,
                            width: isSelected ? 4 : 2,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black26,
                              blurRadius: 12,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.directions_bus,
                          color: Colors.white,
                          size: 27,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(
                children: [
                  _TopStatusPanel(
                    activeBusCount: filteredBuses.length,
                  ),
                  const SizedBox(height: 12),
                  _SearchPanel(
                    controller: searchController,
                    searchQuery: searchQuery,
                    onChanged: (value) {
                      setState(() {
                        searchQuery = value;
                      });
                    },
                    onClear: () {
                      setState(() {
                        searchController.clear();
                        searchQuery = '';
                      });
                    },
                  ),
                ],
              ),
            ),
          ),

          Positioned(
            right: 16,
            bottom: 240,
            child: _MapButtons(
              isFollowingBus: isFollowingBus,
              onZoomIn: () {
                setState(() {
                  isFollowingBus = false;
                });

                mapController.move(
                  mapController.camera.center,
                  mapController.camera.zoom + 1,
                );
              },
              onZoomOut: () {
                setState(() {
                  isFollowingBus = false;
                });

                mapController.move(
                  mapController.camera.center,
                  mapController.camera.zoom - 1,
                );
              },
              onFollow: () {
                if (selectedBus == null) return;

                setState(() {
                  isFollowingBus = true;
                });

                mapController.move(
                  selectedBus!.currentPosition,
                  14.5,
                );
              },
            ),
          ),

          Positioned(
            left: 16,
            right: 16,
            bottom: 22,
            child: _SelectedBusPanel(
              bus: currentSelectedBus,
              isFollowingBus: isFollowingBus,
            ),
          ),
        ],
      ),
    );
  }
}

class _TopStatusPanel extends StatelessWidget {
  final int activeBusCount;

  const _TopStatusPanel({
    required this.activeBusCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 62,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(
            Icons.sensors,
            color: Colors.blue,
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Мониторинг автобусов',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$activeBusCount online',
              style: const TextStyle(
                color: Colors.green,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchPanel extends StatelessWidget {
  final TextEditingController controller;
  final String searchQuery;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const _SearchPanel({
    required this.controller,
    required this.searchQuery,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 16,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: 'Поиск автобуса или маршрута',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: searchQuery.trim().isEmpty
              ? null
              : IconButton(
            onPressed: onClear,
            icon: const Icon(Icons.close),
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 17,
          ),
        ),
      ),
    );
  }
}

class _MapButtons extends StatelessWidget {
  final bool isFollowingBus;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onFollow;

  const _MapButtons({
    required this.isFollowingBus,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onFollow,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _MapButton(
          icon: Icons.add,
          onTap: onZoomIn,
        ),
        const SizedBox(height: 1),
        _MapButton(
          icon: Icons.remove,
          onTap: onZoomOut,
        ),
        const SizedBox(height: 10),
        _MapButton(
          icon: isFollowingBus ? Icons.gps_fixed : Icons.gps_not_fixed,
          onTap: onFollow,
        ),
      ],
    );
  }
}

class _MapButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _MapButton({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.96),
      borderRadius: BorderRadius.circular(14),
      elevation: 4,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon),
        ),
      ),
    );
  }
}

class _SelectedBusPanel extends StatelessWidget {
  final MonitoringBusModel? bus;
  final bool isFollowingBus;

  const _SelectedBusPanel({
    required this.bus,
    required this.isFollowingBus,
  });

  @override
  Widget build(BuildContext context) {
    if (bus == null) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.97),
          borderRadius: BorderRadius.circular(28),
          boxShadow: const [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 22,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: const Text(
          'Автобус не найден',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 5,
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: bus!.color,
                child: const Icon(
                  Icons.directions_bus,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Автобус №${bus!.busNumber}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Маршрут №${bus!.routeNumber}',
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
              _OnlineBadge(isFollowingBus: isFollowingBus),
            ],
          ),
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              bus!.routeName,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(
                Icons.location_on,
                size: 20,
                color: Colors.blue,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Координаты: '
                      '${bus!.currentPosition.latitude.toStringAsFixed(4)}, '
                      '${bus!.currentPosition.longitude.toStringAsFixed(4)}',
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OnlineBadge extends StatelessWidget {
  final bool isFollowingBus;

  const _OnlineBadge({
    required this.isFollowingBus,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: isFollowingBus
            ? Colors.green.withValues(alpha: 0.12)
            : Colors.orange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        isFollowingBus ? 'Отслеживается' : 'Не отслеживается',
        style: TextStyle(
          color: isFollowingBus ? Colors.green : Colors.orange,
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
    );
  }
}