import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/app_user_profile.dart';
import '../../models/monitoring_bus_model.dart';

class FirebaseDispatcherRequestService {
  final FirebaseFirestore _firestore;

  FirebaseDispatcherRequestService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  Future<String> createRequest({
    required AppUserProfile driver,
    required MonitoringBusModel bus,
    String? reason,
  }) async {
    final document = _firestore.collection('dispatcher_requests').doc();
    final trimmedReason = reason?.trim() ?? '';

    await document.set({
      'driverId': driver.uid,
      'driverName': driver.name,
      'employeeId': driver.employeeId,
      'driverEmail': driver.email,
      'dispatcherPhone': driver.dispatcherPhone,
      'busNumber': bus.busNumber,
      'routeNumber': bus.routeNumber,
      'reason': trimmedReason,
      'hasReason': trimmedReason.isNotEmpty,
      'status': 'new',
      'chatVisible': true,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    return document.id;
  }

  bool _isActiveChat(Map<String, dynamic> data) {
    final status = (data['status'] as String? ?? '').toLowerCase();
    return data['chatVisible'] == true &&
        status != 'closed' &&
        status != 'completed' &&
        status != 'resolved' &&
        status != 'response_sent';
  }

  int _createdAtMilliseconds(Map<String, dynamic> data) {
    final createdAt = data['createdAt'];
    if (createdAt is Timestamp) {
      return createdAt.millisecondsSinceEpoch;
    }
    return 0;
  }

  Map<String, dynamic>? _latestActiveRequest(
      Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
      ) {
    final activeRequests = docs
        .map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()})
        .where(_isActiveChat)
        .toList();

    if (activeRequests.isEmpty) return null;

    activeRequests.sort(
          (a, b) => _createdAtMilliseconds(b).compareTo(
        _createdAtMilliseconds(a),
      ),
    );

    return activeRequests.first;
  }

  Stream<Map<String, dynamic>?> watchActiveDriverChat(String driverId) {
    return _firestore
        .collection('dispatcher_requests')
        .where('driverId', isEqualTo: driverId)
        .snapshots()
        .map((snapshot) => _latestActiveRequest(snapshot.docs));
  }

  Stream<Map<String, dynamic>?> watchActiveDispatcherChat() {
    return _firestore
        .collection('dispatcher_requests')
        .snapshots()
        .map((snapshot) => _latestActiveRequest(snapshot.docs));
  }

  Stream<Map<String, dynamic>> watchRequestsCreatedAfter(DateTime startedAt) {
    final startedAtTimestamp = Timestamp.fromDate(startedAt);

    return _firestore
        .collection('dispatcher_requests')
        .where('createdAt', isGreaterThan: startedAtTimestamp)
        .snapshots()
        .expand(
          (snapshot) => snapshot.docChanges
          .where((change) => change.type == DocumentChangeType.added)
          .map((change) {
        return <String, dynamic>{
          'id': change.doc.id,
          ...change.doc.data()!,
        };
      }),
    );
  }

  Stream<Map<String, dynamic>> watchDriverResponses({
    required String driverId,
    required DateTime startedAt,
  }) {
    return _firestore
        .collection('dispatcher_requests')
        .where('driverId', isEqualTo: driverId)
        .snapshots()
        .expand(
          (snapshot) => snapshot.docChanges
          .where((change) => change.type == DocumentChangeType.modified)
          .map((change) {
        return <String, dynamic>{
          'id': change.doc.id,
          ...change.doc.data()!,
        };
      }),
    );
  }

  Stream<List<Map<String, dynamic>>> watchChatMessages(String requestId) {
    return _firestore
        .collection('dispatcher_requests')
        .doc(requestId)
        .collection('messages')
        .orderBy('createdAt')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map((doc) {
        return <String, dynamic>{
          'id': doc.id,
          ...doc.data(),
        };
      }).toList(),
    );
  }

  Future<void> sendChatMessage({
    required String requestId,
    required String senderId,
    required String senderName,
    required String senderRole,
    required String text,
  }) async {
    final trimmedText = text.trim();
    if (trimmedText.isEmpty) return;

    await _firestore
        .collection('dispatcher_requests')
        .doc(requestId)
        .collection('messages')
        .add({
      'senderId': senderId,
      'senderName': senderName,
      'senderRole': senderRole,
      'text': trimmedText,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> markAsViewed(String requestId) {
    return _firestore.collection('dispatcher_requests').doc(requestId).update({
      'status': 'viewed',
      'viewedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> sendCallbackIn15Minutes(String requestId) {
    return _firestore.collection('dispatcher_requests').doc(requestId).update({
      'status': 'response_sent',
      'chatVisible': false,
      'dispatcherAction': 'callback_15',
      'dispatcherResponseText': 'Диспетчер свяжется с вами в течение 15 минут',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> markContactStarted(String requestId) {
    return _firestore.collection('dispatcher_requests').doc(requestId).update({
      'status': 'in_contact',
      'chatVisible': true,
      'dispatcherAction': 'chat_opened',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> closeChat(String requestId) {
    return _firestore.collection('dispatcher_requests').doc(requestId).update({
      'status': 'closed',
      'chatVisible': false,
      'closedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
