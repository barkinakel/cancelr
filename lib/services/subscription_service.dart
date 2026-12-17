import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/subscription.dart';

// Firestore access for one user's list: users/{uid}/subscriptions.
class SubscriptionService {
  SubscriptionService(this.uid);

  final String uid;

  CollectionReference<Map<String, dynamic>> get _collection =>
      FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('subscriptions');

  Stream<List<Subscription>> watchAll() {
    return _collection.orderBy('endDate').snapshots().map(
          (snapshot) => snapshot.docs
              .map((doc) => Subscription.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  Future<void> add(Subscription entry) {
    return _collection.add({
      ...entry.toMap(),
      'createdBy': uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> update(Subscription entry) {
    return _collection.doc(entry.id).update(entry.toMap());
  }

  Future<void> setStatus(String id, EntryStatus status) {
    return _collection.doc(id).update({'status': status.name});
  }

  Future<void> moveEndDate(Subscription entry) {
    return _collection.doc(entry.id).update({
      'endDate': Timestamp.fromDate(entry.endDate),
      'billingDay': entry.billingDay,
    });
  }

  Future<void> delete(String id) {
    return _collection.doc(id).delete();
  }
}
