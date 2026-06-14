import 'dart:async';
import 'dart:collection';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../data/repositories/bus_repository.dart';
import '../../data/repositories/dispatcher_request_repository.dart';
import '../auth/login_screen.dart';
import '../monitoring/monitoring_screen.dart';

class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({super.key});

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> {
  final BusRepository busRepository = BusRepository();
  final DispatcherRequestRepository dispatcherRequestRepository =
  DispatcherRequestRepository();

  final Queue<Map<String, dynamic>> _pendingRequests =
  Queue<Map<String, dynamic>>();
  final Set<String> _handledRequestIds = <String>{};

  StreamSubscription<Map<String, dynamic>>? _requestsSubscription;
  bool _isShowingRequest = false;

  @override
  void initState() {
    super.initState();
    _startDispatcherRequestsListener();
  }

  void _startDispatcherRequestsListener() {
    final startedAt = DateTime.now();

    _requestsSubscription = dispatcherRequestRepository
        .watchRequestsCreatedAfter(startedAt)
        .listen(
          (request) {
        if (!mounted || request['status'] != 'new') return;

        final requestId = request['id'] as String?;
        if (requestId == null || !_handledRequestIds.add(requestId)) return;

        _pendingRequests.add(request);
        unawaited(_showNextRequest());
      },
      onError: (Object error) {
        debugPrint('Ошибка прослушивания обращений: $error');
      },
    );
  }

  Future<void> _logout() async {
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
            'После выхода потребуется снова ввести почту и пароль диспетчера.',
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

    await _requestsSubscription?.cancel();
    await FirebaseAuth.instance.signOut();

    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
    );
  }

  Future<void> _showNextRequest() async {
    if (!mounted || _isShowingRequest || _pendingRequests.isEmpty) return;

    _isShowingRequest = true;
    final request = _pendingRequests.removeFirst();

    final requestId = request['id'] as String;
    final driverName = request['driverName'] as String? ?? 'Водитель';
    final routeNumber = request['routeNumber'] as String? ?? 'не указан';
    final employeeId = request['employeeId'] as String? ?? 'не указан';
    final reason = (request['reason'] as String? ?? '').trim();
    final driverEmail = request['driverEmail'] as String? ?? '';
    final dispatcherPhone = request['dispatcherPhone'] as String? ?? '';

    final action = await showDialog<_DispatcherRequestAction>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(
            Icons.notification_important_rounded,
            color: Colors.orange,
            size: 34,
          ),
          title: const Text(
            'Новое обращение',
            textAlign: TextAlign.center,
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _RequestInfoRow(
                  icon: Icons.person_rounded,
                  title: driverName,
                  subtitle: 'Табельный номер: $employeeId',
                ),
                const SizedBox(height: 10),
                _RequestInfoRow(
                  icon: Icons.directions_bus_filled,
                  title: 'Автобус №$routeNumber',
                  subtitle: 'Активная смена водителя',
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F6F8),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Причина обращения',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        reason.isEmpty ? 'Водитель не указал причину' : reason,
                        style: TextStyle(
                          color: reason.isEmpty
                              ? Colors.grey.shade600
                              : Colors.black87,
                          fontSize: 14,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                _DispatcherRequestAction.callbackIn15Minutes,
              ),
              child: const Text('Свяжусь в течение 15 минут'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(
                dialogContext,
                _DispatcherRequestAction.contactDriver,
              ),
              icon: const Icon(Icons.chat_rounded),
              label: const Text('Связаться с водителем'),
            ),
          ],
        );
      },
    );

    try {
      if (action == _DispatcherRequestAction.callbackIn15Minutes) {
        await dispatcherRequestRepository.sendCallbackIn15Minutes(requestId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Водителю отправлено уведомление'),
            ),
          );
        }
      } else if (action == _DispatcherRequestAction.contactDriver) {
        await dispatcherRequestRepository.markContactStarted(requestId);
        if (mounted) {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => _DriverContactScreen(
                driverName: driverName,
                employeeId: employeeId,
                routeNumber: routeNumber,
                driverEmail: driverEmail,
                dispatcherPhone: dispatcherPhone,
                reason: reason,
              ),
            ),
          );
        }
      } else {
        await dispatcherRequestRepository.markAsViewed(requestId);
      }
    } catch (error) {
      debugPrint('Не удалось обработать обращение: $error');
    } finally {
      _isShowingRequest = false;
      if (_pendingRequests.isNotEmpty) {
        unawaited(_showNextRequest());
      }
    }
  }

  @override
  void dispose() {
    _requestsSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: busRepository.watchBuses(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Color(0xFFF4F6F8),
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (snapshot.hasError) {
          return const Scaffold(
            backgroundColor: Color(0xFFF4F6F8),
            body: Center(
              child: Text('Ошибка загрузки данных из Firebase'),
            ),
          );
        }

        final buses = snapshot.data ?? [];

        final totalBuses = buses.length;
        final regularBuses =
            buses.where((bus) => bus['category'] == 'regular').length;
        final suburbanBuses =
            buses.where((bus) => bus['category'] == 'suburban').length;
        final nightBuses =
            buses.where((bus) => bus['category'] == 'night').length;

        return Scaffold(
          backgroundColor: const Color(0xFFF4F6F8),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
              children: [
                _HeaderCard(
                  totalBuses: totalBuses,
                  onLogout: _logout,
                ),
                const SizedBox(height: 18),
                _OpenMapCard(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MonitoringScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 18),
                const Text(
                  'Сводка по автобусам',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _StatisticCard(
                        title: 'Городские',
                        value: regularBuses.toString(),
                        icon: Icons.directions_bus,
                        color: Colors.blue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatisticCard(
                        title: 'Пригородные',
                        value: suburbanBuses.toString(),
                        icon: Icons.route,
                        color: Colors.orange,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _StatisticCard(
                        title: 'Ночные',
                        value: nightBuses.toString(),
                        icon: Icons.nightlight_round,
                        color: Colors.deepOrange,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatisticCard(
                        title: 'Всего',
                        value: totalBuses.toString(),
                        icon: Icons.analytics_outlined,
                        color: Colors.indigo,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

enum _DispatcherRequestAction {
  callbackIn15Minutes,
  contactDriver,
}

class _RequestInfoRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _RequestInfoRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: Colors.blue.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: Colors.blue, size: 24),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DriverContactScreen extends StatefulWidget {
  final String driverName;
  final String employeeId;
  final String routeNumber;
  final String driverEmail;
  final String dispatcherPhone;
  final String reason;

  const _DriverContactScreen({
    required this.driverName,
    required this.employeeId,
    required this.routeNumber,
    required this.driverEmail,
    required this.dispatcherPhone,
    required this.reason,
  });

  @override
  State<_DriverContactScreen> createState() => _DriverContactScreenState();
}

class _DriverContactScreenState extends State<_DriverContactScreen> {
  final TextEditingController messageController = TextEditingController();
  final List<String> localMessages = <String>[];

  @override
  void dispose() {
    messageController.dispose();
    super.dispose();
  }

  void _showUnavailableMessage(String title) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$title доступна как элемент интерфейса прототипа')),
    );
  }

  void _sendLocalMessage() {
    final text = messageController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      localMessages.add(text);
      messageController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: AppBar(
        title: const Text('Связь с водителем'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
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
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: Colors.blue.withValues(alpha: 0.12),
                    child: const Icon(
                      Icons.person_rounded,
                      color: Colors.blue,
                      size: 32,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.driverName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Автобус №${widget.routeNumber} • ${widget.employeeId}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (widget.driverEmail.trim().isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            widget.driverEmail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.grey.shade500,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  _CircleActionButton(
                    icon: Icons.call_rounded,
                    color: Colors.green,
                    onTap: () => _showUnavailableMessage('Обычная связь'),
                  ),
                  const SizedBox(width: 8),
                  _CircleActionButton(
                    icon: Icons.videocam_rounded,
                    color: Colors.deepPurple,
                    onTap: () => _showUnavailableMessage('Видеосвязь'),
                  ),
                ],
              ),
            ),
            if (widget.reason.trim().isNotEmpty)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Причина обращения: ${widget.reason}',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.76,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Ожидается сообщение диспетчера.',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  for (final message in localMessages) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.76,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          message,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 12,
                    offset: Offset(0, -3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: messageController,
                      minLines: 1,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: 'Введите сообщение...',
                        filled: true,
                        fillColor: const Color(0xFFF4F6F8),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  InkWell(
                    onTap: _sendLocalMessage,
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.blue,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _CircleActionButton({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 22),
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  final int totalBuses;
  final VoidCallback onLogout;

  const _HeaderCard({
    required this.totalBuses,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Colors.blue,
            Color(0xFF1565C0),
          ],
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
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Icon(
              Icons.directions_bus_filled,
              color: Colors.white,
              size: 38,
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Автобусный парк №2',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Система мониторинга транспорта',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    '$totalBuses автобуса в системе',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Tooltip(
            message: 'Выйти из системы',
            child: InkWell(
              onTap: onLogout,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.logout_rounded,
                  color: Colors.white,
                  size: 26,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OpenMapCard extends StatelessWidget {
  final VoidCallback onTap;

  const _OpenMapCard({
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 18,
              offset: Offset(0, 7),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.map_rounded,
                color: Colors.blue,
                size: 34,
              ),
            ),
            const SizedBox(width: 16),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Онлайн-мониторинг',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Открыть карту движения автобусов в реальном времени',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.blue,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.arrow_forward_ios_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatisticCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatisticCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 122,
      padding: const EdgeInsets.all(16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: color,
            size: 28,
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
