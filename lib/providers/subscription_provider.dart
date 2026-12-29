import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

import '../data/sample_data.dart';
import '../models/subscription.dart';
import '../services/notification_service.dart';
import '../services/subscription_service.dart';

// Holds the signed-in user's list and keeps it in sync with Firestore.
class SubscriptionProvider extends ChangeNotifier {
  SubscriptionProvider() {
    _authSub = FirebaseAuth.instance.authStateChanges().listen(_onUserChanged);
    _lifecycle = AppLifecycleListener(onResume: _rollOverKept);
  }

  StreamSubscription<User?>? _authSub;
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<SubscriptionList>? _dataSub;
  SubscriptionService? _service;
  final _notifications = NotificationService();

  List<Subscription> _items = [];
  bool _isLoading = true;
  String? _error;
  bool _isOffline = false;
  Timer? _offlineTimer;

  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isOffline => _isOffline;

  List<Subscription> get upcoming {
    final list = _items.where((s) => s.status != EntryStatus.cancelled).toList();
    list.sort((a, b) => a.endDate.compareTo(b.endDate));
    return list;
  }

  List<Subscription> get cancelled {
    final list = _items.where((s) => s.status == EntryStatus.cancelled).toList();
    list.sort((a, b) => b.endDate.compareTo(a.endDate));
    return list;
  }

  Subscription? byId(String id) {
    for (final s in _items) {
      if (s.id == id) return s;
    }
    return null;
  }

  double get monthlyTotal {
    double total = 0;
    for (final s in upcoming) {
      total += s.monthlyCost;
    }
    return total;
  }

  double get savedTotal {
    double total = 0;
    for (final s in cancelled) {
      total += s.savedSoFar(); // cumulative, see Subscription.savedSoFar
    }
    return total;
  }

  // The cancelled entry with the closest saving, or null if there is none.
  Subscription? get nextSaving {
    Subscription? next;
    for (final s in cancelled) {
      if (next == null || s.nextSavingDate().isBefore(next.nextSavingDate())) {
        next = s;
      }
    }
    return next;
  }

  void _onUserChanged(User? user) {
    _dataSub?.cancel();
    _items = [];
    _error = null;
    _setFromCache(false);

    if (user == null) {
      _service = null;
      _isLoading = false;
      notifyListeners();
      syncReminders();
      return;
    }

    _service = SubscriptionService(user.uid);
    _isLoading = true;
    notifyListeners();

    _dataSub = _service!.watchAll().listen(
      (list) {
        final isFirstLoad = _isLoading;
        _items = list.items;
        _setFromCache(list.fromCache);
        _isLoading = false;
        _error = null;
        notifyListeners();
        syncReminders();
        if (isFirstLoad) _rollOverKept();
      },
      onError: (Object e) {
        _isLoading = false;
        _error = 'Could not load your list. Check your connection.';
        notifyListeners();
      },
    );
  }

  // Waits a little, because every start shows the saved copy first.
  void _setFromCache(bool fromCache) {
    if (!fromCache) {
      _offlineTimer?.cancel();
      _offlineTimer = null;
      _isOffline = false;
      return;
    }
    _offlineTimer ??= Timer(const Duration(seconds: 3), () {
      _isOffline = true;
      notifyListeners();
    });
  }

  // Runs when the list loads and when the app comes back to the front.
  void _rollOverKept() {
    final service = _service;
    if (service == null) return;

    for (final s in _items) {
      if (s.status == EntryStatus.kept && s.daysLeft() < 0) {
        // If it fails, it is tried again the next time the app opens.
        service.moveEndDate(s.rolledOver()).catchError((_) {});
      }
    }
  }

  // Also called by Settings when notifications are turned on or off.
  Future<void> syncReminders() => _notifications.sync(upcoming);

  void retry() => _onUserChanged(FirebaseAuth.instance.currentUser);

  SubscriptionService get _signedInService {
    final service = _service;
    if (service == null) throw StateError('No user is signed in.');
    return service;
  }

  // The list updates itself from the stream, so these only write.
  Future<void> add(Subscription entry) => _signedInService.add(entry);

  Future<void> update(Subscription entry) => _signedInService.update(entry);

  Future<void> remove(String id) => _signedInService.delete(id);

  Future<void> markCancelled(String id) =>
      _signedInService.setStatus(id, EntryStatus.cancelled);

  Future<void> markKept(String id) =>
      _signedInService.setStatus(id, EntryStatus.kept);

  // Debug helper: fills an empty account with the Step 2 sample entries.
  Future<void> addSampleEntries() async {
    for (final entry in buildSampleSubscriptions()) {
      await _signedInService.add(entry);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _authSub?.cancel();
    _dataSub?.cancel();
    _offlineTimer?.cancel();
    super.dispose();
  }
}
