import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/subscription.dart';

// The list, and whether it came from the copy saved on the phone.
class SubscriptionList {
  const SubscriptionList(this.items, {required this.fromCache});

  final List<Subscription> items;
  final bool fromCache;
}

// Firestore access for one user's list: users/{uid}/subscriptions.
class SubscriptionService {
  SubscriptionService(this.uid);

  final String uid;

  CollectionReference<Map<String, dynamic>> get _collection =>
      FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('subscriptions');

  // Metadata changes tell us when the connection is lost or comes back.
  Stream<SubscriptionList> watchAll() {
    return _collection
        .orderBy('endDate')
        .snapshots(includeMetadataChanges: true)
        .map(
          (snapshot) => SubscriptionList(
            snapshot.docs
                .map((doc) => Subscription.fromMap(doc.id, doc.data()))
                .toList(),
            fromCache: snapshot.metadata.isFromCache,
          ),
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
