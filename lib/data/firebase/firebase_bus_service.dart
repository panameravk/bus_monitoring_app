import 'package:cloud_firestore/cloud_firestore.dart';

class FirebaseBusService {
  final FirebaseFirestore _firestore;

  FirebaseBusService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  Future<List<Map<String, dynamic>>> getBuses() async {
    final snapshot = await _firestore.collection('buses').get();

    return snapshot.docs
        .map(
          (document) => {
        'id': document.id,
        ...document.data(),
      },
    )
        .toList();
  }

  Stream<List<Map<String, dynamic>>> watchBuses() {
    return _firestore.collection('buses').snapshots().map(
          (snapshot) => snapshot.docs
          .map(
            (document) => {
          'id': document.id,
          ...document.data(),
        },
      )
          .toList(),
    );
  }

  Future<List<Map<String, dynamic>>> getStopsByBusId(String busId) async {
    final snapshot = await _firestore
        .collection('buses')
        .doc(busId)
        .collection('stops')
        .orderBy('order')
        .get();

    return snapshot.docs
        .map(
          (document) => {
        'id': document.id,
        ...document.data(),
      },
    )
        .toList();
  }
}
