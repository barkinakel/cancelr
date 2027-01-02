import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:cancelr/models/subscription.dart';
import 'package:cancelr/providers/subscription_provider.dart';
import 'package:cancelr/screens/detail_screen.dart';

// Owner: Onat
// Widget tests for the Detail screen. A fake provider stands in for the real
// one, so the tests need no Firebase and no network.
class FakeProvider extends ChangeNotifier implements SubscriptionProvider {
  FakeProvider({required this.isOffline, this.entries = const []});

  @override
  bool isOffline;
  final List<Subscription> entries;

  @override
  bool get isLoading => false;
  @override
  String? get error => null;
  @override
  Subscription? byId(String id) {
    for (final entry in entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  void goOnline() {
    isOffline = false;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Subscription _netflix() {
  final today = DateTime.now();
  return Subscription(
    id: 'netflix',
    name: 'Netflix',
    type: EntryType.freeTrial,
    category: SubscriptionCategory.entertainment,
    startDate: today,
    endDate: today.add(const Duration(days: 5)),
    price: 15,
  );
}

// Opens Detail with the entry's id as the route argument, like Home does.
Future<void> _openDetail(
  WidgetTester tester,
  FakeProvider provider,
  String id,
) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<SubscriptionProvider>.value(
      value: provider,
      child: MaterialApp(
        onGenerateRoute: (settings) => MaterialPageRoute(
          settings: RouteSettings(name: settings.name, arguments: id),
          builder: (_) => const DetailScreen(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Detail shows the offline banner only while offline',
      (tester) async {
    final provider = FakeProvider(isOffline: true, entries: [_netflix()]);
    await _openDetail(tester, provider, 'netflix');

    // The saved copy is still shown, with the banner.
    expect(find.text('DAYS LEFT ON NETFLIX'), findsOneWidget);
    expect(find.textContaining("You're offline"), findsOneWidget);

    // Connection back: the banner goes away by itself.
    provider.goOnline();
    await tester.pump();
    expect(find.textContaining("You're offline"), findsNothing);
  });

  testWidgets('Detail says when the entry no longer exists', (tester) async {
    await _openDetail(tester, FakeProvider(isOffline: false), 'deleted-id');

    expect(find.text('This entry no longer exists.'), findsOneWidget);
    // No buttons for an entry that is gone.
    expect(find.text('I cancelled it'), findsNothing);
  });

  testWidgets('Detail says the charge date passed for an undecided trial',
      (tester) async {
    final today = DateTime.now();
    final ended = Subscription(
      id: 'spotify',
      name: 'Spotify',
      type: EntryType.freeTrial,
      category: SubscriptionCategory.entertainment,
      startDate: today.subtract(const Duration(days: 30)),
      endDate: today.subtract(const Duration(days: 2)),
      price: 6,
    );
    await _openDetail(
      tester,
      FakeProvider(isOffline: false, entries: [ended]),
      'spotify',
    );

    // Issue #20: no "0 days left" for a date that already passed.
    expect(find.text('CHARGED? DECIDE'), findsOneWidget);
    expect(find.textContaining('Did you cancel in time?'), findsOneWidget);
    expect(find.textContaining('DAYS LEFT'), findsNothing);
  });
}