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
  }) async {
    final document = _firestore.collection('dispatcher_requests').doc();

    await document.set({
      'driverId': driver.uid,
      'driverName': driver.name,
      'employeeId': driver.employeeId,
      'busNumber': bus.busNumber,
      'routeNumber': bus.routeNumber,
      'status': 'new',
      'createdAt': FieldValue.serverTimestamp(),
    });

    return document.id;
  }
}
