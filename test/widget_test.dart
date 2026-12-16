import 'package:flutter_test/flutter_test.dart';

import 'package:cancelr/data/sample_data.dart';
import 'package:cancelr/data/user_settings.dart';
import 'package:cancelr/models/subscription.dart';
import 'package:cancelr/screens/login_screen.dart';
import 'package:cancelr/services/auth_service.dart';
import 'package:cancelr/utils/validation_utils.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUp(() {
    SampleData.reset();
    UserSettings.reset();
  });

  // Firebase is not available in widget tests, so the Login screen is
  // tested on its own. Validation runs before any Firebase call.
  testWidgets('login shows the form', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    expect(find.text('CANCELR'), findsOneWidget);
    expect(find.text('Log in'), findsOneWidget);
  });

  testWidgets('login shows inline errors for empty fields', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    await tester.tap(find.text('Log in'));
    await tester.pump();
    expect(find.text('Enter your email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
  });

  test('auth errors become readable messages', () {
    expect(AuthService.messageFor('invalid-credential'), 'Wrong email or password.');
    expect(AuthService.messageFor('email-already-in-use'),
        'An account already exists for this email.');
    expect(AuthService.messageFor('something-new'),
        'Something went wrong. Please try again.');
  });

  test('subscription survives toMap and fromMap', () {
    final original = SampleData.byId('netflix')!;
    final copy = Subscription.fromMap(original.id, original.toMap());

    expect(copy.name, original.name);
    expect(copy.type, original.type);
    expect(copy.category, original.category);
    expect(copy.price, original.price);
    expect(copy.endDate, original.endDate);
  });

  test('fromMap uses defaults for missing fields', () {
    final entry = Subscription.fromMap('x', {});

    expect(entry.name, '');
    expect(entry.type, EntryType.freeTrial);
    expect(entry.status, EntryStatus.active);
    expect(entry.price, 0);
  });

  test('validation utils check email and passwords', () {
    expect(ValidationUtils.validateEmail('boran@email.com'), isNull);
    expect(ValidationUtils.validateEmail('boran@'), 'Enter a valid email');
    expect(ValidationUtils.validatePassword('123'), isNotNull);
    expect(ValidationUtils.validateConfirmPassword('abc123', 'abc124'),
        'Passwords do not match');
  });

  test('sample data sorts upcoming entries and totals them', () {
    final upcoming = SampleData.upcoming;

    expect(upcoming.first.name, 'Netflix');
    for (var i = 1; i < upcoming.length; i++) {
      expect(upcoming[i - 1].endDate.isAfter(upcoming[i].endDate), isFalse);
    }
    expect(SampleData.monthlyTotal, 48);
    expect(SampleData.savedTotal, 26);

    SampleData.markCancelled('netflix');
    expect(SampleData.cancelled.any((s) => s.id == 'netflix'), isTrue);
    expect(SampleData.monthlyTotal, 33);

    SampleData.remove('spotify');
    expect(SampleData.byId('spotify'), isNull);
  });

  test('daysLeft counts whole days from today', () {
    final today = DateTime(2026, 11, 5, 18);
    final entry = Subscription(
      id: 'x',
      name: 'X',
      type: EntryType.freeTrial,
      category: SubscriptionCategory.software,
      startDate: DateTime(2026, 10, 8),
      endDate: DateTime(2026, 11, 7, 9),
      price: 15,
    );
    expect(entry.daysLeft(today), 2);
  });
}
