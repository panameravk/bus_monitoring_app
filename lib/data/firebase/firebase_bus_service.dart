import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/monitoring_bus_model.dart';

class FirebaseBusService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> uploadBuses(List<MonitoringBusModel> buses) async {
    final batch = _firestore.batch();

    for (final bus in buses) {
      final busRef = _firestore.collection('buses').doc(bus.busNumber);

      batch.set(busRef, {
        'busNumber': bus.busNumber,
        'routeNumber': bus.routeNumber,
        'routeName': bus.routeName,
        'category': bus.category,
        'technicalStatus': bus.technicalStatus,
        'isReturnDirection': bus.isReturnDirection,
        'isActive': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      for (int i = 0; i < bus.stops.length; i++) {
        final stop = bus.stops[i];

        final stopRef = busRef.collection('stops').doc(i.toString());

        batch.set(stopRef, {
          'name': stop.name,
          'latitude': stop.position.latitude,
          'longitude': stop.position.longitude,
          'order': i,
        });
      }
    }

    await batch.commit();
  }

  Future<List<Map<String, dynamic>>> getBuses() async {
    final snapshot = await _firestore.collection('buses').get();

    return snapshot.docs.map((doc) {
      return {
        'id': doc.id,
        ...doc.data(),
      };
    }).toList();
  }

  Stream<List<Map<String, dynamic>>> watchBuses() {
    return _firestore.collection('buses').snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return {
          'id': doc.id,
          ...doc.data(),
        };
      }).toList();
    });
  }

  Future<List<Map<String, dynamic>>> getStopsByBusId(String busId) async {
    final snapshot = await _firestore
        .collection('buses')
        .doc(busId)
        .collection('stops')
        .orderBy('order')
        .get();

    return snapshot.docs.map((doc) {
      return {
        'id': doc.id,
        ...doc.data(),
      };
    }).toList();
  }
}