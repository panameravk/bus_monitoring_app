import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/bus_location_model.dart';

class FirebaseLocationService {
  final FirebaseFirestore _firestore;

  FirebaseLocationService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  Future<void> startDriverShift({
    required String busNumber,
    required String routeNumber,
    required double latitude,
    required double longitude,
    required String driverId,
    required String movementPhase,
  }) async {
    final document = _firestore.collection('bus_locations').doc(busNumber);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(document);
      final data = snapshot.data();
      final assignedDriverId = data?['driverId'] as String?;

      if (snapshot.exists && assignedDriverId != driverId) {
        throw StateError('Этот автобус уже используется другим водителем');
      }

      transaction.set(document, {
        'busNumber': busNumber,
        'routeNumber': routeNumber,
        'latitude': latitude,
        'longitude': longitude,
        'driverId': driverId,
        'movementPhase': movementPhase,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> updateBusLocation({
    required String busNumber,
    required String routeNumber,
    required double latitude,
    required double longitude,
    required String driverId,
    required String movementPhase,
  }) async {
    await _firestore.collection('bus_locations').doc(busNumber).set({
      'busNumber': busNumber,
      'routeNumber': routeNumber,
      'latitude': latitude,
      'longitude': longitude,
      'driverId': driverId,
      'movementPhase': movementPhase,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Stream<List<BusLocationModel>> watchActiveBusLocations() {
    return _firestore
        .collection('bus_locations')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
          .map(
            (document) => BusLocationModel.fromMap(
          document.id,
          document.data(),
        ),
      )
          .toList(),
    );
  }

  Future<void> stopDriverShift({
    required String busNumber,
    required String driverId,
  }) async {
    final document = _firestore.collection('bus_locations').doc(busNumber);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(document);

      if (!snapshot.exists) return;

      final data = snapshot.data();
      final assignedDriverId = data?['driverId'] as String?;

      if (assignedDriverId != driverId) {
        throw StateError('Нельзя завершить смену другого водителя');
      }

      transaction.delete(document);
    });
  }
}
