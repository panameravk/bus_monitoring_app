import '../../models/app_user_profile.dart';
import '../../models/monitoring_bus_model.dart';
import '../firebase/firebase_dispatcher_request_service.dart';

class DispatcherRequestRepository {
  final FirebaseDispatcherRequestService _requestService;

  DispatcherRequestRepository({
    FirebaseDispatcherRequestService? requestService,
  }) : _requestService = requestService ?? FirebaseDispatcherRequestService();

  Future<String> createRequest({
    required AppUserProfile driver,
    required MonitoringBusModel bus,
    String? reason,
  }) {
    return _requestService.createRequest(
      driver: driver,
      bus: bus,
      reason: reason,
    );
  }

  Stream<Map<String, dynamic>?> watchActiveDriverChat(String driverId) {
    return _requestService.watchActiveDriverChat(driverId);
  }

  Stream<Map<String, dynamic>?> watchActiveDispatcherChat() {
    return _requestService.watchActiveDispatcherChat();
  }

  Stream<Map<String, dynamic>> watchRequestsCreatedAfter(DateTime startedAt) {
    return _requestService.watchRequestsCreatedAfter(startedAt);
  }

  Stream<Map<String, dynamic>> watchDriverResponses({
    required String driverId,
    required DateTime startedAt,
  }) {
    return _requestService.watchDriverResponses(
      driverId: driverId,
      startedAt: startedAt,
    );
  }

  Stream<List<Map<String, dynamic>>> watchChatMessages(String requestId) {
    return _requestService.watchChatMessages(requestId);
  }

  Future<void> sendChatMessage({
    required String requestId,
    required String senderId,
    required String senderName,
    required String senderRole,
    required String text,
  }) {
    return _requestService.sendChatMessage(
      requestId: requestId,
      senderId: senderId,
      senderName: senderName,
      senderRole: senderRole,
      text: text,
    );
  }

  Future<void> markAsViewed(String requestId) {
    return _requestService.markAsViewed(requestId);
  }

  Future<void> sendCallbackIn15Minutes(String requestId) {
    return _requestService.sendCallbackIn15Minutes(requestId);
  }

  Future<void> markContactStarted(String requestId) {
    return _requestService.markContactStarted(requestId);
  }

  Future<void> closeChat(String requestId) {
    return _requestService.closeChat(requestId);
  }
}
