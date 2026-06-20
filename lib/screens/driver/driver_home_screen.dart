import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../data/repositories/bus_repository.dart';
import '../../data/repositories/dispatcher_request_repository.dart';
import '../../data/repositories/location_repository.dart';
import '../../models/app_user_profile.dart';
import '../../models/monitoring_bus_model.dart';
import '../../services/router_service.dart';
import '../auth/login_screen.dart';
import 'driver_chat_screen.dart';

class DriverHomeScreen extends StatefulWidget {
  final AppUserProfile profile;

  const DriverHomeScreen({
    super.key,
    required this.profile,
  });

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  static const Duration _locationUpdateInterval = Duration(seconds: 2);

  final BusRepository busRepository = BusRepository();
  final LocationRepository locationRepository = LocationRepository();
  final DispatcherRequestRepository dispatcherRequestRepository =
  DispatcherRequestRepository();
  final RouterService routerService = RouterService();

  final List<MonitoringBusModel> buses = [];

  MonitoringBusModel? selectedBus;
  Timer? locationTimer;
  StreamSubscription<Map<String, dynamic>>? driverResponsesSubscription;
  final Set<String> handledDispatcherResponses = <String>{};

  bool isLoading = true;
  bool isShiftStarted = false;
  bool isPreparingRoute = false;
  bool isSendingLocation = false;
  bool isSendingDispatcherRequest = false;
  String? loadError;

  @override
  void initState() {
    super.initState();
    loadBuses();
    startDriverResponsesListener();
  }


  void startDriverResponsesListener() {
    final driverId = widget.profile.uid;
    final startedAt = DateTime.now();

    driverResponsesSubscription = dispatcherRequestRepository
        .watchDriverResponses(
      driverId: driverId,
      startedAt: startedAt,
    )
        .listen(
          (request) {
        if (!mounted) return;

        final requestId = request['id'] as String?;
        final action = request['dispatcherAction'] as String?;
        final responseText = request['dispatcherResponseText'] as String?;

        if (requestId == null || action == null) {
          return;
        }

        final actionKey = '$requestId:$action';
        if (!handledDispatcherResponses.add(actionKey)) {
          return;
        }

        if (action == 'callback_15') {
          unawaited(_showDispatcherResponse(
            responseText ?? 'Диспетчер свяжется с вами в течение 15 минут',
          ));
        } else if (action == 'chat_opened') {
          _showMessage('Диспетчер открыл чат. Блок чата находится внизу меню.');
        }
      },
      onError: (Object error) {
        debugPrint('Ошибка прослушивания ответа диспетчера: $error');
      },
    );
  }

  Future<void> _showDispatcherResponse(String message) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(
            Icons.support_agent_rounded,
            color: Colors.blue,
            size: 36,
          ),
          title: const Text(
            'Ответ диспетчера',
            textAlign: TextAlign.center,
          ),
          content: Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              height: 1.45,
              fontWeight: FontWeight.w700,
            ),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Понятно'),
            ),
          ],
        );
      },
    );
  }

  Future<void> loadBuses() async {
    try {
      final loadedBuses = await busRepository.getMonitoringBuses();

      if (!mounted) return;

      setState(() {
        buses
          ..clear()
          ..addAll(loadedBuses);
        isLoading = false;
        loadError = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        loadError = error.toString();
      });
    }
  }

  void showBusSelector() {
    if (buses.isEmpty || isShiftStarted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _DriverBusSelectorSheet(
        buses: buses,
        selectedBus: selectedBus,
        onSelected: (bus) {
          Navigator.pop(context);
          setState(() {
            selectedBus = bus;
          });
        },
      ),
    );
  }

  Future<void> toggleShift() async {
    if (isShiftStarted) {
      await stopShift();
    } else {
      await startShift();
    }
  }

  Future<void> startShift() async {
    final bus = selectedBus;
    final currentUser = FirebaseAuth.instance.currentUser;

    if (bus == null) {
      _showMessage('Сначала выберите автобус');
      return;
    }


    if (currentUser == null) {
      _showMessage('Пользователь не авторизован');
      return;
    }

    try {
      // Каждая новая смена выбранного автобуса должна начинаться
      // с первой точки прямого направления, даже если этот же автобус
      // ранее завершил смену на середине или в обратном направлении.
      bus.resetForNewShift();
      await prepareRoadRoute(bus);
      bus.resetForNewShift();

      await locationRepository.startDriverShift(
        busNumber: bus.busNumber,
        routeNumber: bus.routeNumber,
        latitude: bus.currentPosition.latitude,
        longitude: bus.currentPosition.longitude,
        driverId: currentUser.uid,
        movementPhase: bus.movementPhase,
      );

      if (!mounted) return;

      setState(() {
        isShiftStarted = true;
      });

      startLocationUpdates();
      _showMessage('Смена начата. Автобус №${bus.routeNumber} на линии');
    } catch (error) {
      _showMessage(_readableError(error));
    }
  }

  Future<void> prepareRoadRoute(MonitoringBusModel bus) async {
    if (bus.roadLoaded) return;

    setState(() => isPreparingRoute = true);

    try {
      final waypoints = bus.getWaypointsForCurrentPhase();
      final roadPoints = await routerService.getRoute(waypoints);

      if (roadPoints.length > waypoints.length) {
        bus.updateRoutePoints(roadPoints);
      }

      bus.roadLoaded = true;
    } finally {
      if (mounted) {
        setState(() => isPreparingRoute = false);
      }
    }
  }

  void startLocationUpdates() {
    locationTimer?.cancel();

    locationTimer = Timer.periodic(
      _locationUpdateInterval,
          (_) {
        unawaited(sendNextLocation());
      },
    );
  }

  Future<void> sendNextLocation() async {
    final bus = selectedBus;
    final currentUser = FirebaseAuth.instance.currentUser;

    if (!isShiftStarted ||
        isSendingLocation ||
        bus == null ||
        currentUser == null) {
      return;
    }

    isSendingLocation = true;

    try {
      if (!bus.roadLoaded) {
        await prepareRoadRoute(bus);
      }

      bus.moveSmooth();

      await locationRepository.updateBusLocation(
        busNumber: bus.busNumber,
        routeNumber: bus.routeNumber,
        latitude: bus.currentPosition.latitude,
        longitude: bus.currentPosition.longitude,
        driverId: currentUser.uid,
        movementPhase: bus.movementPhase,
      );

      if (!mounted) return;
    } catch (error) {
      debugPrint('Ошибка передачи координат: $error');
    } finally {
      isSendingLocation = false;
    }
  }

  Future<void> stopShift() async {
    final bus = selectedBus;
    final currentUser = FirebaseAuth.instance.currentUser;

    if (bus == null || currentUser == null) return;

    locationTimer?.cancel();
    locationTimer = null;

    try {
      await locationRepository.stopDriverShift(
        busNumber: bus.busNumber,
        driverId: currentUser.uid,
      );

      if (!mounted) return;

      setState(() {
        isShiftStarted = false;
      });

      _showMessage('Смена завершена');
    } catch (error) {
      if (mounted) {
        setState(() => isShiftStarted = true);
        startLocationUpdates();
      }
      _showMessage(_readableError(error));
    }
  }

  Future<void> sendDispatcherRequest() async {
    final bus = selectedBus;

    if (!isShiftStarted || bus == null) {
      _showMessage('Обращение доступно только во время активной смены');
      return;
    }

    if (isSendingDispatcherRequest) return;

    ScaffoldMessenger.of(context).clearSnackBars();

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        String? selectedReason;
        final reasons = <String>[
          'Проблема на маршруте',
          'Нужна связь с диспетчером',
          'Задержка движения',
          'Другая причина',
        ];

        return StatefulBuilder(
          builder: (context, setDialogState) {
            final dispatcherPhone = widget.profile.dispatcherPhone.trim();
            final hasDispatcherPhone = dispatcherPhone.isNotEmpty &&
                dispatcherPhone != 'Не указан';

            return AlertDialog(
              title: const Text('Служебное обращение'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${widget.profile.name}\n'
                          'Автобус №${bus.routeNumber}\n'
                          'Табельный номер: ${widget.profile.employeeId}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.phone_in_talk_rounded,
                            color: Colors.blue,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              hasDispatcherPhone
                                  ? 'Номер диспетчера: $dispatcherPhone'
                                  : 'Номер диспетчера: не указан',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Выберите причину обращения',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: reasons.map((reason) {
                        return _ReasonChip(
                          text: reason,
                          selected: selectedReason == reason,
                          onTap: () => setDialogState(() {
                            selectedReason = reason;
                          }),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Отмена'),
                ),
                FilledButton.icon(
                  onPressed: selectedReason == null
                      ? null
                      : () => Navigator.pop(dialogContext, selectedReason),
                  icon: const Icon(Icons.send_rounded),
                  label: const Text('Отправить'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result == null || !mounted) return;

    setState(() => isSendingDispatcherRequest = true);

    try {
      final requestId = await dispatcherRequestRepository.createRequest(
        driver: widget.profile,
        bus: bus,
        reason: result,
      );

      if (!mounted) return;

      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => DriverChatScreen(
            requestId: requestId,
            title: 'Чат с диспетчером',
            senderId: widget.profile.uid,
            senderName: widget.profile.name,
            senderRole: 'driver',
            driverName: widget.profile.name,
            employeeId: widget.profile.employeeId,
            routeNumber: bus.routeNumber,
            driverEmail: widget.profile.email,
            reason: result,
            emptyMessage: 'Обращение отправлено. Ожидайте ответ диспетчера.',
          ),
        ),
      );
    } catch (error) {
      _showMessage('Не удалось отправить служебное обращение: $error');
    } finally {
      if (mounted) {
        setState(() => isSendingDispatcherRequest = false);
      }
    }
  }

  Future<void> logout() async {
    if (isShiftStarted) {
      _showMessage('Перед выходом завершите активную смену');
      return;
    }

    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(
            Icons.logout_rounded,
            color: Colors.blue,
            size: 34,
          ),
          title: const Text(
            'Выйти из системы?',
            textAlign: TextAlign.center,
          ),
          content: const Text(
            'После выхода потребуется снова ввести почту и пароль водителя.',
            textAlign: TextAlign.center,
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Выйти'),
            ),
          ],
        );
      },
    ) ??
        false;

    if (!shouldLogout || !mounted) return;

    await FirebaseAuth.instance.signOut();

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
    );
  }

  String _readableError(Object error) {
    final message = error.toString();
    return message.startsWith('Bad state: ')
        ? message.substring('Bad state: '.length)
        : 'Не удалось обновить смену: $message';
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    locationTimer?.cancel();
    driverResponsesSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF4F6F8),
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (loadError != null) {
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
                  'Ошибка загрузки автобусов:\n$loadError',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      isLoading = true;
                      loadError = null;
                    });
                    loadBuses();
                  },
                  child: const Text('Повторить'),
                ),
              ],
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
            _DriverHeaderCard(
              profile: widget.profile,
              onLogout: logout,
            ),
            const SizedBox(height: 14),
            _DriverProfileCard(profile: widget.profile),
            const SizedBox(height: 18),
            _DriverActionCard(
              icon: Icons.directions_bus_filled,
              title: 'Выбор автобуса',
              subtitle: selectedBus == null
                  ? 'Выберите автобус перед началом смены'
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
              subtitle: isPreparingRoute
                  ? 'Подготавливаем дорожную траекторию...'
                  : selectedBus == null
                  ? 'Сначала необходимо выбрать автобус'
                  : isShiftStarted
                  ? 'Координаты передаются диспетчеру'
                  : 'Выпустить выбранный автобус на линию',
              color: isShiftStarted ? Colors.red : Colors.green,
              onTap: isPreparingRoute ? null : toggleShift,
              trailing: isPreparingRoute
                  ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              )
                  : null,
            ),
            const SizedBox(height: 12),
            _DriverActionCard(
              icon: Icons.support_agent_rounded,
              title: 'Служебное обращение',
              subtitle: !isShiftStarted
                  ? 'Доступно после начала смены'
                  : isSendingDispatcherRequest
                  ? 'Отправляем обращение...'
                  : widget.profile.dispatcherPhone.trim().isNotEmpty &&
                  widget.profile.dispatcherPhone != 'Не указан'
                  ? 'Диспетчер: ${widget.profile.dispatcherPhone}'
                  : 'Сообщить диспетчеру о рабочей ситуации',
              color: Colors.deepPurple,
              onTap: isShiftStarted && !isSendingDispatcherRequest
                  ? sendDispatcherRequest
                  : null,
              trailing: isSendingDispatcherRequest
                  ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              )
                  : null,
            ),
            const SizedBox(height: 12),
            _OpenDriverChatBlock(
              profile: widget.profile,
              repository: dispatcherRequestRepository,
            ),
          ],
        ),
      ),
    );
  }

}


class _OpenDriverChatBlock extends StatelessWidget {
  final AppUserProfile profile;
  final DispatcherRequestRepository repository;

  const _OpenDriverChatBlock({
    required this.profile,
    required this.repository,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, dynamic>?>(
      stream: repository.watchActiveDriverChat(profile.uid),
      builder: (context, snapshot) {
        final request = snapshot.data;
        if (request == null) return const SizedBox.shrink();

        final requestId = request['id'] as String?;
        if (requestId == null || requestId.isEmpty) {
          return const SizedBox.shrink();
        }

        final reason = request['reason'] as String? ?? '';
        final routeNumber = request['routeNumber'] as String? ?? '';
        final employeeId = request['employeeId'] as String? ?? profile.employeeId;
        final driverEmail = request['driverEmail'] as String? ?? profile.email;
        final driverName = request['driverName'] as String? ?? profile.name;

        return _DriverActionCard(
          icon: Icons.chat_bubble_rounded,
          title: 'Открытый чат',
          subtitle: reason.trim().isEmpty
              ? 'Перейти в чат с диспетчером'
              : 'Причина: $reason',
          color: Colors.teal,
          onTap: () {
            Navigator.push<void>(
              context,
              MaterialPageRoute<void>(
                builder: (_) => DriverChatScreen(
                  requestId: requestId,
                  title: 'Чат с диспетчером',
                  senderId: profile.uid,
                  senderName: profile.name,
                  senderRole: 'driver',
                  driverName: driverName,
                  employeeId: employeeId,
                  routeNumber: routeNumber,
                  driverEmail: driverEmail,
                  reason: reason,
                  emptyMessage: 'Сообщений пока нет. Напишите диспетчеру.',
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _DriverHeaderCard extends StatelessWidget {
  final AppUserProfile profile;
  final VoidCallback onLogout;

  const _DriverHeaderCard({
    required this.profile,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1565C0), Colors.blue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withValues(alpha: 0.28),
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
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Text(
              profile.initials,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Кабинет водителя',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  profile.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Выйти',
            onPressed: onLogout,
            icon: const Icon(Icons.logout_rounded, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _DriverProfileCard extends StatelessWidget {
  final AppUserProfile profile;

  const _DriverProfileCard({required this.profile});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.badge_outlined, color: Colors.blue, size: 30),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Табельный номер: ${profile.employeeId}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  profile.email,
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (profile.dispatcherPhone.trim().isNotEmpty &&
                    profile.dispatcherPhone != 'Не указан') ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.support_agent_rounded,
                        size: 17,
                        color: Colors.blue,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Диспетчер: ${profile.dispatcherPhone}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Водитель',
              style: TextStyle(
                color: Colors.blue,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}



class _ReasonChip extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback onTap;

  const _ReasonChip({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? Colors.blue.withValues(alpha: 0.14)
              : const Color(0xFFF4F6F8),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? Colors.blue : Colors.grey.shade300,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: selected ? Colors.blue : Colors.grey.shade700,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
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
  final Widget? trailing;

  const _DriverActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
    this.trailing,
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
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(icon, color: color, size: 30),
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
              trailing ??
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
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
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

                return Opacity(
                  opacity: 1,
                  child: InkWell(
                    onTap: () => onSelected(bus),
                    borderRadius: BorderRadius.circular(22),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Colors.blue.withValues(alpha: 0.08)
                            : Colors.white,
                        border: Border.all(
                          color: isSelected ? Colors.blue : Colors.grey.shade200,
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
                              color: bus.color.withValues(alpha: 0.12),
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
