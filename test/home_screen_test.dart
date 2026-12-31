import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cancelr/models/subscription.dart';
import 'package:cancelr/providers/subscription_provider.dart';
import 'package:cancelr/screens/home_screen.dart';

// Owner: Barkın
// Stands in for the real provider, so no Firebase is needed.
class FakeProvider extends ChangeNotifier implements SubscriptionProvider {
  FakeProvider({required this.isOffline});

  @override
  bool isOffline;
  @override
  bool get isLoading => false;
  @override
  String? get error => null;
  @override
  List<Subscription> get upcoming => [
        _entry('1', 'Netflix', SubscriptionCategory.entertainment),
        _entry('2', 'Figma', SubscriptionCategory.software),
      ];

  void goOnline() {
    isOffline = false;
    notifyListeners();
  }

  // Never finishes, like a Firestore write without a connection.
  @override
  Future<void> remove(String id) => Completer<void>().future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Subscription _entry(String id, String name, SubscriptionCategory category) {
  final today = DateTime.now();
  return Subscription(
    id: id,
    name: name,
    type: EntryType.freeTrial,
    category: category,
    startDate: today,
    endDate: today.add(const Duration(days: 5)),
    price: 10,
    logoUrl: 'https://example.com/$id.png',
  );
}

Future<void> _openHome(WidgetTester tester, FakeProvider provider) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<SubscriptionProvider>.value(
      value: provider,
      child: const MaterialApp(home: HomeScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('offline message goes away when the connection is back',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final provider = FakeProvider(isOffline: true);
    await _openHome(tester, provider);

    expect(find.textContaining("You're offline"), findsOneWidget);
    expect(find.text('Netflix'), findsOneWidget);

    provider.goOnline();
    await tester.pump();
    expect(find.textContaining("You're offline"), findsNothing);
    expect(find.text('Netflix'), findsOneWidget);
  });

  testWidgets('Home restores the saved filter', (tester) async {
    SharedPreferences.setMockInitialValues({'home_filter': 'software'});
    await _openHome(tester, FakeProvider(isOffline: false));

    expect(find.text('Figma'), findsOneWidget);
    expect(find.text('Netflix'), findsNothing);
  });

  testWidgets('Home ignores a broken saved filter', (tester) async {
    SharedPreferences.setMockInitialValues({'home_filter': 'not-a-category'});
    await _openHome(tester, FakeProvider(isOffline: false));

    expect(find.text('Figma'), findsOneWidget);
    expect(find.text('Netflix'), findsOneWidget);
  });

  testWidgets('deleting while offline shows a message', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _openHome(tester, FakeProvider(isOffline: true));

    await tester.tap(find.byTooltip('Remove').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pump(const Duration(seconds: 9));
    await tester.pump();

    expect(find.textContaining('Netflix will be deleted'), findsOneWidget);
  });

  testWidgets('logos load again when the connection is back', (tester) async {
    SharedPreferences.setMockInitialValues({});
    var requests = 0;
    debugNetworkImageHttpClientProvider = () {
      requests++;
      throw const SocketException('No connection');
    };

    final provider = FakeProvider(isOffline: true);
    await _openHome(tester, provider);
    expect(requests, 2);

    provider.goOnline();
    await tester.pumpAndSettle();
    expect(requests, 4);

    debugNetworkImageHttpClientProvider = null;
  });
}
