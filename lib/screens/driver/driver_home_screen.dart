import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../data/repositories/location_repository.dart';
import '../../data/repositories/bus_repository.dart';
import '../../models/monitoring_bus_model.dart';

class DriverHomeScreen extends StatefulWidget {
  const DriverHomeScreen({super.key});

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  final BusRepository busRepository = BusRepository();
  final LocationRepository locationRepository = LocationRepository();

  List<MonitoringBusModel> buses = [];
  MonitoringBusModel? selectedBus;

  bool isLoading = true;
  bool isShiftStarted = false;
  String? loadError;

  @override
  void initState() {
    super.initState();
    loadBuses();
  }

  Future<void> loadBuses() async {
    try {
      final loadedBuses = await busRepository.getMonitoringBuses();

      if (!mounted) return;

      setState(() {
        buses = loadedBuses;
        isLoading = false;
        loadError = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        loadError = e.toString();
      });
    }
  }

  void showBusSelector() {
    if (buses.isEmpty) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) {
        return _DriverBusSelectorSheet(
          buses: buses,
          selectedBus: selectedBus,
          onSelected: (bus) {
            Navigator.pop(context);

            setState(() {
              selectedBus = bus;
              isShiftStarted = false;
            });
          },
        );
      },
    );
  }

  Future<void> toggleShift() async {
    final bus = selectedBus;

    if (bus == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Сначала выберите автобус'),
        ),
      );
      return;
    }

    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Пользователь не авторизован'),
        ),
      );
      return;
    }

    try {
      if (!isShiftStarted) {
        await locationRepository.startDriverShift(
          busNumber: bus.busNumber,
          routeNumber: bus.routeNumber,
          latitude: bus.currentPosition.latitude,
          longitude: bus.currentPosition.longitude,
          driverId: currentUser.uid,
        );

        if (!mounted) return;

        setState(() {
          isShiftStarted = true;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Смена начата. Автобус №${bus.routeNumber}'),
          ),
        );
      } else {
        await locationRepository.stopDriverShift(
          busNumber: bus.busNumber,
        );

        if (!mounted) return;

        setState(() {
          isShiftStarted = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Смена завершена'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Ошибка обновления смены: $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF4F6F8),
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (loadError != null) {
      return Scaffold(
        backgroundColor: const Color(0xFFF4F6F8),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Ошибка загрузки автобусов:\n$loadError',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
          children: [
            const _DriverHeaderCard(),

            const SizedBox(height: 18),

            _DriverStatusCard(
              selectedBus: selectedBus,
              isShiftStarted: isShiftStarted,
            ),

            const SizedBox(height: 18),

            _DriverActionCard(
              icon: Icons.directions_bus_filled,
              title: 'Выбор автобуса',
              subtitle: selectedBus == null
                  ? 'Назначьте автобус, с которого будут передаваться координаты'
                  : 'Выбран автобус №${selectedBus!.routeNumber}',
              color: Colors.blue,
              onTap: isShiftStarted ? null : showBusSelector,
            ),

            const SizedBox(height: 12),

            _DriverActionCard(
              icon: isShiftStarted
                  ? Icons.stop_circle_rounded
                  : Icons.play_circle_fill_rounded,
              title: isShiftStarted ? 'Завершить смену' : 'Начать смену',
              subtitle: selectedBus == null
                  ? 'Для начала смены необходимо выбрать автобус'
                  : isShiftStarted
                  ? 'Передача данных активна для автобуса №${selectedBus!.routeNumber}'
                  : 'Начать передачу данных по выбранному автобусу',
              color: isShiftStarted ? Colors.red : Colors.green,
              onTap: toggleShift,
            ),

            const SizedBox(height: 12),

            _DriverActionCard(
              icon: Icons.location_on_rounded,
              title: 'Передача геолокации',
              subtitle: isShiftStarted
                  ? 'Координаты будут отправляться следующим этапом разработки'
                  : 'Функция станет активной после начала смены',
              color: Colors.green,
              onTap: null,
            ),

            const SizedBox(height: 12),

            _DriverActionCard(
              icon: Icons.build_circle_rounded,
              title: 'Техническое состояние',
              subtitle: selectedBus == null
                  ? 'Выберите автобус для просмотра состояния'
                  : selectedBus!.technicalStatus,
              color: _getStatusColor(selectedBus?.technicalStatus),
              onTap: null,
            ),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(String? status) {
    switch (status) {
      case 'Исправен':
        return Colors.green;
      case 'В заявке на ремонт':
        return Colors.orange;
      case 'Поврежден, ждёт мастеров':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }
}

class _DriverHeaderCard extends StatelessWidget {
  const _DriverHeaderCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF1565C0),
            Colors.blue,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withOpacity(0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.18),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Icon(
              Icons.person_pin_circle_rounded,
              color: Colors.white,
              size: 40,
            ),
          ),
          const SizedBox(width: 18),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Кабинет водителя',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Передача данных о движении автобуса',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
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

class _DriverStatusCard extends StatelessWidget {
  final MonitoringBusModel? selectedBus;
  final bool isShiftStarted;

  const _DriverStatusCard({
    required this.selectedBus,
    required this.isShiftStarted,
  });

  @override
  Widget build(BuildContext context) {
    final hasBus = selectedBus != null;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: hasBus
                  ? Colors.blue.withOpacity(0.12)
                  : Colors.orange.withOpacity(0.12),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(
              hasBus
                  ? Icons.directions_bus_filled
                  : Icons.pending_actions_rounded,
              color: hasBus ? Colors.blue : Colors.orange,
              size: 30,
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasBus
                      ? 'Автобус №${selectedBus!.routeNumber}'
                      : 'Автобус не выбран',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  hasBus
                      ? '${selectedBus!.directionTitle} • ${selectedBus!.routeName}'
                      : 'Выберите автобус для начала смены',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (hasBus) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isShiftStarted
                          ? Colors.green.withOpacity(0.12)
                          : Colors.grey.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      isShiftStarted ? 'Смена активна' : 'Смена не начата',
                      style: TextStyle(
                        color: isShiftStarted ? Colors.green : Colors.grey,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DriverActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback? onTap;

  const _DriverActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Opacity(
        opacity: enabled ? 1 : 0.74,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 14,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(
                  icon,
                  color: color,
                  size: 30,
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: enabled ? Colors.grey : Colors.grey.shade300,
                size: 28,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DriverBusSelectorSheet extends StatelessWidget {
  final List<MonitoringBusModel> buses;
  final MonitoringBusModel? selectedBus;
  final ValueChanged<MonitoringBusModel> onSelected;

  const _DriverBusSelectorSheet({
    required this.buses,
    required this.selectedBus,
    required this.onSelected,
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
      height: MediaQuery.of(context).size.height * 0.72,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 42,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(22, 22, 22, 12),
            child: Row(
              children: [
                Text(
                  'Выберите автобус',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: buses.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final bus = buses[index];
                final isSelected = selectedBus?.busNumber == bus.busNumber;
                final statusColor = _getStatusColor(bus.technicalStatus);

                return InkWell(
                  onTap: () => onSelected(bus),
                  borderRadius: BorderRadius.circular(22),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Colors.blue.withOpacity(0.08)
                          : Colors.white,
                      border: Border.all(
                        color: isSelected
                            ? Colors.blue
                            : Colors.grey.shade200,
                        width: isSelected ? 2 : 1,
                      ),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: bus.color.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(17),
                          ),
                          child: Icon(
                            Icons.directions_bus_filled,
                            color: bus.color,
                            size: 30,
                          ),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Автобус №${bus.routeNumber}',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${bus.directionTitle} • ${bus.routeName}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 7),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  bus.technicalStatus,
                                  style: TextStyle(
                                    color: statusColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          isSelected
                              ? Icons.check_circle
                              : Icons.chevron_right_rounded,
                          color: isSelected ? Colors.blue : Colors.grey,
                        ),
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