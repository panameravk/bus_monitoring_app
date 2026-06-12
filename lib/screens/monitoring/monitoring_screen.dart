import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../data/repositories/bus_repository.dart';
import '../../data/repositories/location_repository.dart';
import '../../models/bus_location_model.dart';
import '../../models/monitoring_bus_model.dart';
import '../../services/router_service.dart';

class MonitoringScreen extends StatefulWidget {
  const MonitoringScreen({super.key});

  @override
  State<MonitoringScreen> createState() => _MonitoringScreenState();
}

class _MonitoringScreenState extends State<MonitoringScreen> {
  final MapController mapController = MapController();
  final TextEditingController searchController = TextEditingController();
  final BusRepository busRepository = BusRepository();
  final LocationRepository locationRepository = LocationRepository();
  final Set<String> activeDriverBusNumbers = {};
  final Map<String, LatLng> movementStartPositions = {};
  final Map<String, LatLng> movementTargetPositions = {};
  final Map<String, LatLng> lastServerPositions = {};
  final Map<String, DateTime> movementStartedAt = {};

  StreamSubscription<List<BusLocationModel>>? locationsSubscription;
  Timer? smoothingTimer;

  static const Duration _smoothingTick = Duration(milliseconds: 40);
  static const Duration _movementDuration = Duration(milliseconds: 2200);
  static const Duration _cameraFollowInterval = Duration(milliseconds: 120);

  DateTime _lastCameraFollowAt = DateTime.fromMillisecondsSinceEpoch(0);

  List<MonitoringBusModel> buses = [];
  MonitoringBusModel? selectedBus;

  bool isLoadingBuses = true;
  bool isConnecting = false;
  bool isFollowingBus = true;
  bool hasOpenedInitialBusList = false;
  String? busesLoadError;
  String searchQuery = '';
  String selectedCategory = 'all';

  @override
  void initState() {
    super.initState();
    startPositionSmoothing();
    loadBusesFromFirebase();
  }

  Future<void> loadBusesFromFirebase() async {
    try {
      final loadedBuses = await busRepository.getMonitoringBuses();

      if (!mounted) return;

      setState(() {
        buses = loadedBuses;
        selectedBus = null;
        isLoadingBuses = false;
        busesLoadError = null;
      });

      startActiveLocationsListener();
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isLoadingBuses = false;
        busesLoadError = error.toString();
      });
    }
  }

  void startActiveLocationsListener() {
    locationsSubscription?.cancel();

    locationsSubscription = locationRepository.watchActiveBusLocations().listen(
      handleActiveLocations,
      onError: (Object error) {
        debugPrint('Ошибка прослушивания bus_locations: $error');
      },
    );
  }

  void startPositionSmoothing() {
    smoothingTimer?.cancel();

    smoothingTimer = Timer.periodic(_smoothingTick, (_) {
      if (!mounted || movementTargetPositions.isEmpty) return;

      final now = DateTime.now();
      var hasChanges = false;

      for (final bus in buses) {
        final start = movementStartPositions[bus.busNumber];
        final target = movementTargetPositions[bus.busNumber];
        final startedAt = movementStartedAt[bus.busNumber];

        if (start == null || target == null || startedAt == null) continue;

        final distanceToTarget = const Distance().as(
          LengthUnit.Meter,
          bus.currentPosition,
          target,
        );

        // При слишком большом скачке не рисуем автобус через весь город.
        if (distanceToTarget > 500) {
          bus.updateExternalPosition(target);
          movementStartPositions.remove(bus.busNumber);
          movementStartedAt.remove(bus.busNumber);
          hasChanges = true;
          continue;
        }

        final elapsedMs = now.difference(startedAt).inMilliseconds;
        final rawProgress = elapsedMs / _movementDuration.inMilliseconds;
        final progress = rawProgress.clamp(0.0, 1.0).toDouble();
        // Линейная интерполяция не замедляет автобус перед каждой новой
        // координатой и поэтому не создаёт эффект движения рывками.
        final nextPosition = LatLng(
          start.latitude + (target.latitude - start.latitude) * progress,
          start.longitude + (target.longitude - start.longitude) * progress,
        );

        bus.currentPosition = nextPosition;
        hasChanges = true;

        if (progress >= 1.0) {
          bus.updateExternalPosition(target);
          movementStartPositions.remove(bus.busNumber);
          movementTargetPositions.remove(bus.busNumber);
          movementStartedAt.remove(bus.busNumber);
        }
      }

      if (!hasChanges) return;

      setState(() {});

      // Перемещение камеры значительно тяжелее перемещения маркера, поэтому
      // обновляем её реже, чем позицию автобуса.
      if (isFollowingBus &&
          now.difference(_lastCameraFollowAt) >= _cameraFollowInterval) {
        _lastCameraFollowAt = now;
        followSelectedBus();
      }
    });
  }

  void handleActiveLocations(List<BusLocationModel> locations) {
    if (!mounted || buses.isEmpty) return;

    final previousSelectedBusNumber = selectedBus?.busNumber;

    setState(() {
      activeDriverBusNumbers
        ..clear()
        ..addAll(locations.map((location) => location.busNumber));

      movementStartPositions.removeWhere(
            (busNumber, _) => !activeDriverBusNumbers.contains(busNumber),
      );
      movementTargetPositions.removeWhere(
            (busNumber, _) => !activeDriverBusNumbers.contains(busNumber),
      );
      lastServerPositions.removeWhere(
            (busNumber, _) => !activeDriverBusNumbers.contains(busNumber),
      );
      movementStartedAt.removeWhere(
            (busNumber, _) => !activeDriverBusNumbers.contains(busNumber),
      );

      for (final location in locations) {
        final index = buses.indexWhere(
              (bus) => bus.busNumber == location.busNumber,
        );

        if (index == -1) continue;

        final bus = buses[index];
        final previousServerPosition =
        lastServerPositions[location.busNumber];

        // Первая координата устанавливается сразу. Все последующие координаты
        // становятся целевыми точками для плавного движения маркера.
        if (previousServerPosition == null) {
          bus.updateExternalPosition(location.position);
          lastServerPositions[location.busNumber] = location.position;
          continue;
        }

        final serverDistance = const Distance().as(
          LengthUnit.Meter,
          previousServerPosition,
          location.position,
        );

        // Firestore может повторно прислать тот же snapshot. Не запускаем
        // новую анимацию, если координата фактически не изменилась.
        if (serverDistance < 0.5) continue;

        movementStartPositions[location.busNumber] = bus.currentPosition;
        movementTargetPositions[location.busNumber] = location.position;
        movementStartedAt[location.busNumber] = DateTime.now();
        lastServerPositions[location.busNumber] = location.position;
      }

      final filteredBuses = getFilteredBuses();
      final selectedIsAvailable = selectedBus != null &&
          filteredBuses.any(
                (bus) => bus.busNumber == selectedBus!.busNumber,
          );

      if (!selectedIsAvailable) {
        selectedBus = filteredBuses.isEmpty ? null : filteredBuses.first;
        isFollowingBus = selectedBus != null;
      }
    });

    final selectedChanged =
        previousSelectedBusNumber != selectedBus?.busNumber;

    if (selectedChanged && selectedBus != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || selectedBus == null) return;
        mapController.move(selectedBus!.currentPosition, 14.5);
        loadRoadForSelectedBus();
      });
    } else if (selectedBus != null && isFollowingBus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) followSelectedBus();
      });
    }

    final activeBuses = getFilteredBuses();
    if (!hasOpenedInitialBusList && activeBuses.isNotEmpty) {
      hasOpenedInitialBusList = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showBusListBottomSheet(getFilteredBuses());
      });
    }
  }

  Future<void> loadRoadForSelectedBus() async {
    final bus = selectedBus;
    if (bus == null || !activeDriverBusNumbers.contains(bus.busNumber)) return;

    if (bus.roadLoaded) {
      if (mounted) setState(() => isConnecting = false);
      return;
    }

    setState(() => isConnecting = true);

    try {
      final currentPosition = bus.currentPosition;
      final waypoints = bus.stops.isNotEmpty
          ? bus.stops.map((stop) => stop.position).toList()
          : bus.routePoints;
      final roadPoints = await RouterService().getRoute(waypoints);

      if (!mounted) return;

      setState(() {
        if (roadPoints.length > waypoints.length) {
          bus.updateRoutePoints(roadPoints);
          bus.updateExternalPosition(currentPosition);
        }

        bus.roadLoaded = true;
        isConnecting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => isConnecting = false);
      debugPrint('Ошибка построения маршрута выбранного автобуса: $error');
    }
  }

  void followSelectedBus() {
    if (!isFollowingBus || selectedBus == null) return;

    mapController.move(
      selectedBus!.currentPosition,
      mapController.camera.zoom,
    );
  }

  void selectBus(MonitoringBusModel bus) {
    if (!activeDriverBusNumbers.contains(bus.busNumber)) return;

    setState(() {
      selectedBus = bus;
      isFollowingBus = true;
    });

    mapController.move(bus.currentPosition, 14.5);
    loadRoadForSelectedBus();
  }

  List<MonitoringBusModel> getFilteredBuses() {
    final query = searchQuery.trim().toLowerCase();

    return buses.where((bus) {
      final isOnLine = activeDriverBusNumbers.contains(bus.busNumber);
      final matchesSearch = query.isEmpty ||
          bus.busNumber.toLowerCase().contains(query) ||
          bus.routeNumber.toLowerCase().contains(query) ||
          bus.routeName.toLowerCase().contains(query);
      final matchesCategory =
          selectedCategory == 'all' || bus.category == selectedCategory;

      return isOnLine && matchesSearch && matchesCategory;
    }).toList();
  }

  void applyCurrentFilters() {
    final filteredBuses = getFilteredBuses();

    setState(() {
      selectedBus = filteredBuses.isEmpty ? null : filteredBuses.first;
      isFollowingBus = selectedBus != null;
    });

    if (selectedBus != null) {
      mapController.move(selectedBus!.currentPosition, 14.5);
      loadRoadForSelectedBus();
    }
  }

  LatLng getNearestPointOnRoute(
      LatLng stopPosition,
      List<LatLng> routePoints,
      ) {
    if (routePoints.isEmpty) return stopPosition;

    final distance = const Distance();
    LatLng nearestPoint = routePoints.first;
    double minDistance = distance.as(
      LengthUnit.Meter,
      stopPosition,
      nearestPoint,
    );

    for (final point in routePoints) {
      final currentDistance = distance.as(
        LengthUnit.Meter,
        stopPosition,
        point,
      );

      if (currentDistance < minDistance) {
        minDistance = currentDistance;
        nearestPoint = point;
      }
    }

    return nearestPoint;
  }

  void showBusListBottomSheet(List<MonitoringBusModel> activeBuses) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _BusListSheet(
        buses: activeBuses,
        onBusSelected: (bus) {
          Navigator.pop(context);
          selectBus(bus);
        },
      ),
    );
  }

  @override
  void dispose() {
    smoothingTimer?.cancel();
    locationsSubscription?.cancel();
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (isLoadingBuses) {
      return const Scaffold(
        backgroundColor: Color(0xFFF4F6F8),
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (busesLoadError != null) {
      return Scaffold(
        backgroundColor: const Color(0xFFF4F6F8),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_rounded, size: 46, color: Colors.red),
                const SizedBox(height: 14),
                Text(
                  'Ошибка загрузки автобусов из Firebase:\n$busesLoadError',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      isLoadingBuses = true;
                      busesLoadError = null;
                    });
                    loadBusesFromFirebase();
                  },
                  child: const Text('Повторить'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final filteredBuses = getFilteredBuses();
    final currentSelectedBus = selectedBus != null &&
        filteredBuses.any(
              (bus) => bus.busNumber == selectedBus!.busNumber,
        )
        ? selectedBus
        : null;

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: mapController,
            options: MapOptions(
              initialCenter: currentSelectedBus?.currentPosition ??
                  const LatLng(59.9400, 30.3100),
              initialZoom: 13,
              onPositionChanged: (position, hasGesture) {
                if (hasGesture && isFollowingBus) {
                  setState(() => isFollowingBus = false);
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate:
                'https://api.maptiler.com/maps/streets/{z}/{x}/{y}.png?key=pPbNTDatSAhfxKZsaeQb',
                userAgentPackageName: 'com.example.bus_monitoring_app',
                retinaMode: false,
                maxZoom: 19,
              ),
              if (currentSelectedBus != null)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: currentSelectedBus.routePoints,
                      strokeWidth: 2.8,
                      color: currentSelectedBus.color.withValues(alpha: 0.78),
                    ),
                  ],
                ),
              if (currentSelectedBus != null)
                MarkerLayer(
                  markers: currentSelectedBus.stops.map((stop) {
                    final stopPoint = getNearestPointOnRoute(
                      stop.position,
                      currentSelectedBus.routePoints,
                    );

                    return Marker(
                      point: stopPoint,
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      child: Tooltip(
                        message: stop.name,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: currentSelectedBus.color,
                              width: 3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.18),
                                blurRadius: 5,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: currentSelectedBus.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              MarkerLayer(
                markers: filteredBuses.map((bus) {
                  final isSelected = selectedBus?.busNumber == bus.busNumber;
                  final isBroken = !bus.canMove;
                  final hasRepairRequest = bus.hasRepairRequest;

                  return Marker(
                    point: bus.currentPosition,
                    width: isSelected ? 50 : 46,
                    height: isSelected ? 50 : 38,
                    alignment: Alignment.center,
                    child: GestureDetector(
                      onTap: () => selectBus(bus),
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOut,
                            width: isSelected ? 46 : 42,
                            height: isSelected ? 46 : 30,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? bus.color
                                  : isBroken
                                  ? Colors.grey.shade200
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(
                                isSelected ? 16 : 15,
                              ),
                              border: Border.all(
                                color: isBroken
                                    ? Colors.grey
                                    : isSelected
                                    ? Colors.white
                                    : bus.color,
                                width: isSelected ? 3 : 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: isSelected ? 0.30 : 0.18,
                                  ),
                                  blurRadius: isSelected ? 10 : 6,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: isSelected
                                ? Transform.rotate(
                              angle: bus.getDirectionAngle(),
                              child: Icon(
                                Icons.directions_bus_filled,
                                color: Colors.white,
                                size: isBroken ? 20 : 23,
                              ),
                            )
                                : Text(
                              bus.routeNumber,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.visible,
                              style: TextStyle(
                                color: isBroken
                                    ? Colors.grey.shade700
                                    : bus.color,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.4,
                              ),
                            ),
                          ),
                          if (hasRepairRequest)
                            Positioned(
                              right: -1,
                              top: -4,
                              child: Container(
                                width: 17,
                                height: 17,
                                decoration: BoxDecoration(
                                  color: Colors.orange,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.25),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: const Center(
                                  child: Text(
                                    '!',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (isBroken)
                            Positioned(
                              right: -1,
                              top: -4,
                              child: Container(
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.build,
                                  color: Colors.white,
                                  size: 10,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          if (filteredBuses.isEmpty)
            Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 32),
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 18,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.directions_bus_outlined,
                          color: Colors.blue,
                          size: 42,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          activeDriverBusNumbers.isEmpty
                              ? 'Сейчас нет автобусов на линии'
                              : 'По выбранным фильтрам автобусы не найдены',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          activeDriverBusNumbers.isEmpty
                              ? 'Автобус появится после того, как водитель начнёт смену.'
                              : 'Измените поиск или выбранную категорию.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(
                children: [
                  _TopStatusPanel(
                    activeBusCount: filteredBuses.length,
                    isConnecting: isConnecting,
                  ),
                  const SizedBox(height: 12),
                  _SearchPanel(
                    controller: searchController,
                    searchQuery: searchQuery,
                    onChanged: (value) {
                      searchQuery = value;
                      applyCurrentFilters();
                    },
                    onClear: () {
                      searchController.clear();
                      searchQuery = '';
                      applyCurrentFilters();
                    },
                  ),
                  const SizedBox(height: 12),
                  _CategoryFilterPanel(
                    selectedCategory: selectedCategory,
                    onChanged: (category) {
                      selectedCategory = category;
                      applyCurrentFilters();
                    },
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 16,
            bottom: 240,
            child: Column(
              children: [
                _MapActionButton(
                  icon: Icons.arrow_back_ios_new_rounded,
                  onTap: () => Navigator.pop(context),
                ),
                const SizedBox(height: 12),
                _BusListButton(
                  onTap: () => showBusListBottomSheet(filteredBuses),
                ),
              ],
            ),
          ),
          Positioned(
            right: 16,
            bottom: 240,
            child: _MapButtons(
              isFollowingBus: isFollowingBus,
              onZoomIn: () {
                setState(() => isFollowingBus = false);
                mapController.move(
                  mapController.camera.center,
                  mapController.camera.zoom + 1,
                );
              },
              onZoomOut: () {
                setState(() => isFollowingBus = false);
                mapController.move(
                  mapController.camera.center,
                  mapController.camera.zoom - 1,
                );
              },
              onFollow: () {
                if (selectedBus == null) return;
                setState(() => isFollowingBus = true);
                mapController.move(selectedBus!.currentPosition, 14.5);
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
  final bool isConnecting;

  const _TopStatusPanel({
    required this.activeBusCount,
    required this.isConnecting,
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
          isConnecting
              ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
              : const Icon(Icons.sensors, color: Colors.blue),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              isConnecting ? 'Подключение дорог...' : 'Мониторинг автобусов',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (!isConnecting)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                '$activeBusCount online',
                style: const TextStyle(
                  color: Colors.green,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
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
          contentPadding: const EdgeInsets.symmetric(vertical: 15),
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
    final categories = [
      {
        'id': 'all',
        'label': 'Все',
        'icon': Icons.all_inclusive,
        'color': Colors.blue,
      },
      {
        'id': 'regular',
        'label': 'Городские',
        'icon': Icons.directions_bus,
        'color': Colors.blue,
      },
      {
        'id': 'suburban',
        'label': 'Пригородные',
        'icon': Icons.moped,
        'color': Colors.orange,
      },
      {
        'id': 'night',
        'label': 'Ночные',
        'icon': Icons.nightlight_round,
        'color': Colors.deepOrange,
      },
    ];

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final cat = categories[index];
          final isSelected = selectedCategory == cat['id'];
          final color = cat['color'] as Color;

          return GestureDetector(
            onTap: () => onChanged(cat['id'] as String),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: isSelected ? color : Colors.white.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(16),
                boxShadow: isSelected
                    ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.4),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  )
                ]
                    : null,
              ),
              child: Row(
                children: [
                  Icon(
                    cat['icon'] as IconData,
                    size: 18,
                    color: isSelected ? Colors.white : Colors.black87,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    cat['label'] as String,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.black87,
                      fontWeight:
                      isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BusListButton extends StatelessWidget {
  final VoidCallback onTap;

  const _BusListButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: const Icon(Icons.list_alt, color: Colors.blue, size: 28),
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
        _MapActionButton(icon: Icons.add, onTap: onZoomIn),
        const SizedBox(height: 12),
        _MapActionButton(icon: Icons.remove, onTap: onZoomOut),
        const SizedBox(height: 12),
        _MapActionButton(
          icon: isFollowingBus ? Icons.gps_fixed : Icons.gps_not_fixed,
          iconColor: isFollowingBus ? Colors.blue : Colors.black54,
          onTap: onFollow,
        ),
      ],
    );
  }
}

class _MapActionButton extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  const _MapActionButton({
    required this.icon,
    this.iconColor = Colors.black87,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Icon(icon, color: iconColor),
      ),
    );
  }
}

class _SelectedBusPanel extends StatelessWidget {
  final MonitoringBusModel? bus;
  final bool isFollowingBus;

  const _SelectedBusPanel({
    this.bus,
    required this.isFollowingBus,
  });

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Исправен':
        return Colors.green;
      case 'В заявке на ремонт':
        return Colors.orange;
      case 'Поврежден, ждёт мастеров':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (bus == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: bus!.color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  Icons.directions_bus,
                  color: bus!.color,
                  size: 32,
                ),
              ),

              const SizedBox(width: 16),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Автобус №${bus!.routeNumber}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      bus!.directionTitle,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),

                    const SizedBox(height: 3),

                    Text(
                      bus!.routeName,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade500,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              bus!.locationDescription,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),

          const SizedBox(height: 16),

          SizedBox(
            height: 42,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  constraints: const BoxConstraints(
                    maxWidth: 210,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _getStatusColor(bus!.technicalStatus).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    bus!.technicalStatus,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _getStatusColor(bus!.technicalStatus),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),

                const Spacer(),

                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Text(
                    isFollowingBus ? 'Отслеживается' : 'Не отслеживается',
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isFollowingBus ? Colors.green : Colors.orange,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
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

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Исправен':
        return Colors.green;
      case 'В заявке на ремонт':
        return Colors.orange;
      case 'Поврежден, ждёт мастеров':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.7,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(24),
            child: Row(
              children: [
                Text(
                  'Автобусы на линии',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: buses.isEmpty
                ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.directions_bus_outlined,
                      size: 44,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Нет автобусов на линии',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Автобусы появятся после начала смены водителями.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            )
                : ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: buses.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final bus = buses[index];
                final statusColor = _getStatusColor(bus.technicalStatus);

                return InkWell(
                  onTap: () => onBusSelected(bus),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade100),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                color: bus.color.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: Icon(
                                Icons.directions_bus,
                                color: bus.color,
                              ),
                            ),
                            if (bus.hasRepairRequest || !bus.canMove)
                              Positioned(
                                right: -3,
                                top: -3,
                                child: Container(
                                  width: 18,
                                  height: 18,
                                  decoration: BoxDecoration(
                                    color: bus.hasRepairRequest
                                        ? Colors.orange
                                        : Colors.red,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2,
                                    ),
                                  ),
                                  child: Center(
                                    child: bus.hasRepairRequest
                                        ? const Text(
                                      '!',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    )
                                        : const Icon(
                                      Icons.build,
                                      color: Colors.white,
                                      size: 10,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Автобус №${bus.routeNumber}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${bus.directionTitle} • ${bus.routeName}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                bus.locationDescription,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.grey.shade500,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  bus.technicalStatus,
                                  style: TextStyle(
                                    color: statusColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: Colors.grey),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
