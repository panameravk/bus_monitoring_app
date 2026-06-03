import 'package:cloud_firestore/cloud_firestore.dart';

class FirebaseLocationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> startDriverShift({
    required String busNumber,
    required String routeNumber,
    required double latitude,
    required double longitude,
    required String driverId,
  }) async {
    await _firestore.collection('bus_locations').doc(busNumber).set({
      'busNumber': busNumber,
      'routeNumber': routeNumber,
      'latitude': latitude,
      'longitude': longitude,
      'driverId': driverId,
      'isActive': true,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<Map<String, dynamic>>> watchActiveBusLocations() {
    return _firestore
        .collection('bus_locations')
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return {
          'id': doc.id,
          ...doc.data(),
        };
      }).toList();
    });
  }

  Future<void> stopDriverShift({
    required String busNumber,
  }) async {
    await _firestore.collection('bus_locations').doc(busNumber).update({
      'isActive': false,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}