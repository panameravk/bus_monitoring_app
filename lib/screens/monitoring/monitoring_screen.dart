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
  String selectedCategory = 'all';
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
    if (!isFollowingBus || selectedBus == null) return;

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

    mapController.move(bus.currentPosition, 14.5);
  }

  List<MonitoringBusModel> getFilteredBuses() {
    final query = searchQuery.trim().toLowerCase();

    return buses.where((bus) {
      final matchesSearch = query.isEmpty ||
          bus.busNumber.toLowerCase().contains(query) ||
          bus.routeNumber.toLowerCase().contains(query) ||
          bus.routeName.toLowerCase().contains(query);

      final matchesCategory =
          selectedCategory == 'all' || bus.category == selectedCategory;

      return matchesSearch && matchesCategory;
    }).toList();
  }

  void updateSelectedBusAfterFilter(List<MonitoringBusModel> filteredBuses) {
    if (filteredBuses.isEmpty) return;

    if (selectedBus == null || !filteredBuses.contains(selectedBus)) {
      selectedBus = filteredBuses.first;
    }
  }

  void showBusListBottomSheet(List<MonitoringBusModel> buses) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) {
        return _BusListSheet(
          buses: buses,
          onBusSelected: (bus) {
            Navigator.pop(context);
            selectBus(bus);
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredBuses = getFilteredBuses();
    updateSelectedBusAfterFilter(filteredBuses);

    final currentSelectedBus =
    filteredBuses.contains(selectedBus) ? selectedBus : null;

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
                      alpha: isSelected ? 0.85 : 0.25,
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
                  _TopStatusPanel(activeBusCount: filteredBuses.length),
                  const SizedBox(height: 12),
                  _SearchPanel(
                    controller: searchController,
                    searchQuery: searchQuery,
                    onChanged: (value) {
                      setState(() {
                        searchQuery = value;
                        final results = getFilteredBuses();

                        if (results.isNotEmpty) {
                          selectedBus = results.first;
                          isFollowingBus = true;
                          mapController.move(
                            selectedBus!.currentPosition,
                            14.5,
                          );
                        }
                      });
                    },
                    onClear: () {
                      setState(() {
                        searchController.clear();
                        searchQuery = '';
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  _CategoryFilterPanel(
                    selectedCategory: selectedCategory,
                    onChanged: (category) {
                      setState(() {
                        selectedCategory = category;

                        final results = getFilteredBuses();
                        if (results.isNotEmpty) {
                          selectedBus = results.first;
                          isFollowingBus = true;
                          mapController.move(
                            selectedBus!.currentPosition,
                            14.5,
                          );
                        }
                      });
                    },
                  ),
                ],
              ),
            ),
          ),

          Positioned(
            left: 16,
            bottom: 240,
            child: _BusListButton(
              onTap: () => showBusListBottomSheet(filteredBuses),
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
          const Icon(Icons.sensors, color: Colors.blue),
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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

class _CategoryFilterPanel extends StatelessWidget {
  final String selectedCategory;
  final ValueChanged<String> onChanged;

  const _CategoryFilterPanel({
    required this.selectedCategory,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _CategoryChip(
            title: 'Все',
            value: 'all',
            selectedCategory: selectedCategory,
            onChanged: onChanged,
          ),
          _CategoryChip(
            title: 'Обычные',
            value: 'regular',
            selectedCategory: selectedCategory,
            onChanged: onChanged,
          ),
          _CategoryChip(
            title: 'Пригородные',
            value: 'suburban',
            selectedCategory: selectedCategory,
            onChanged: onChanged,
          ),
          _CategoryChip(
            title: 'Ночные',
            value: 'night',
            selectedCategory: selectedCategory,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String title;
  final String value;
  final String selectedCategory;
  final ValueChanged<String> onChanged;

  const _CategoryChip({
    required this.title,
    required this.value,
    required this.selectedCategory,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = selectedCategory == value;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(title),
        selected: isSelected,
        onSelected: (_) => onChanged(value),
        selectedColor: Colors.blue,
        backgroundColor: Colors.white.withValues(alpha: 0.96),
        labelStyle: TextStyle(
          color: isSelected ? Colors.white : Colors.black87,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _BusListButton extends StatelessWidget {
  final VoidCallback onTap;

  const _BusListButton({
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.96),
      borderRadius: BorderRadius.circular(16),
      elevation: 4,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: const SizedBox(
          width: 52,
          height: 52,
          child: Icon(Icons.list),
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
        _MapButton(icon: Icons.add, onTap: onZoomIn),
        const SizedBox(height: 1),
        _MapButton(icon: Icons.remove, onTap: onZoomOut),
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
      return _PanelContainer(
        child: const Text(
          'Автобус не найден',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      );
    }

    return _PanelContainer(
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
              const Icon(Icons.location_on, size: 20, color: Colors.blue),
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

class _PanelContainer extends StatelessWidget {
  final Widget child;

  const _PanelContainer({
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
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
      child: child,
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
      width: 160,
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: isFollowingBus
            ? Colors.green.withValues(alpha: 0.12)
            : Colors.orange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isFollowingBus
                ? Icons.gps_fixed
                : Icons.gps_not_fixed,
            size: 16,
            color: isFollowingBus
                ? Colors.green
                : Colors.orange,
          ),
          const SizedBox(width: 6),
          Text(
            isFollowingBus
                ? 'Отслеживается'
                : 'Не отслеживается',
            style: TextStyle(
              color: isFollowingBus
                  ? Colors.green
                  : Colors.orange,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _BusListSheet extends StatelessWidget {
  final List<MonitoringBusModel> buses;
  final ValueChanged<MonitoringBusModel> onBusSelected;

  const _BusListSheet({
    required this.buses,
    required this.onBusSelected,
  });

  @override
  Widget build(BuildContext context) {
    final regular = buses.where((bus) => bus.category == 'regular').toList();
    final suburban = buses.where((bus) => bus.category == 'suburban').toList();
    final night = buses.where((bus) => bus.category == 'night').toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(30),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 42,
            height: 5,
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          const Text(
            'Список автобусов',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView(
              children: [
                _BusCategorySection(
                  title: 'Обычные автобусы',
                  buses: regular,
                  onBusSelected: onBusSelected,
                ),
                _BusCategorySection(
                  title: 'Пригородные автобусы',
                  buses: suburban,
                  onBusSelected: onBusSelected,
                ),
                _BusCategorySection(
                  title: 'Ночные автобусы',
                  buses: night,
                  onBusSelected: onBusSelected,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BusCategorySection extends StatelessWidget {
  final String title;
  final List<MonitoringBusModel> buses;
  final ValueChanged<MonitoringBusModel> onBusSelected;

  const _BusCategorySection({
    required this.title,
    required this.buses,
    required this.onBusSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (buses.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 8),
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        ...buses.map(
              (bus) => Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: bus.color,
                child: const Icon(
                  Icons.directions_bus,
                  color: Colors.white,
                ),
              ),
              title: Text(
                'Автобус №${bus.busNumber}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(
                'Маршрут №${bus.routeNumber}\n${bus.routeName}',
              ),
              onTap: () => onBusSelected(bus),
            ),
          ),
        ),
      ],
    );
  }
}