import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

enum EntryType {
  freeTrial('Free trial'),
  subscription('Subscription');

  const EntryType(this.label);
  final String label;
}

enum SubscriptionCategory {
  entertainment('Entertainment', AppColors.entertainment),
  software('Software', AppColors.software),
  education('Education', AppColors.education);

  const SubscriptionCategory(this.label, this.color);
  final String label;
  final Color color;
}

enum BillingPeriod {
  monthly('Monthly'),
  yearly('Yearly');

  const BillingPeriod(this.label);
  final String label;
}

enum EntryStatus { active, kept, cancelled }

class Subscription {
  const Subscription({
    required this.id,
    required this.name,
    required this.type,
    required this.category,
    required this.startDate,
    required this.endDate,
    required this.price,
    this.currency = r'$',
    this.billingPeriod = BillingPeriod.monthly,
    this.reminderDaysBefore = 3,
    this.status = EntryStatus.active,
    this.cancellationUrl,
    this.notes,
    this.logoUrl,
    this.createdBy = '',
    this.createdAt,
    this.billingDay,
  });

  // Missing or wrong fields fall back to safe defaults.
  factory Subscription.fromMap(String id, Map<String, dynamic> map) {
    return Subscription(
      id: id,
      name: map['name'] as String? ?? '',
      type: EntryType.values.asNameMap()[map['type']] ?? EntryType.freeTrial,
      category: SubscriptionCategory.values.asNameMap()[map['category']] ??
          SubscriptionCategory.entertainment,
      startDate: _toDate(map['startDate']),
      endDate: _toDate(map['endDate']),
      price: (map['price'] as num?)?.toDouble() ?? 0,
      currency: map['currency'] as String? ?? r'$',
      billingPeriod: BillingPeriod.values.asNameMap()[map['billingPeriod']] ??
          BillingPeriod.monthly,
      reminderDaysBefore: (map['reminderDaysBefore'] as num?)?.toInt() ?? 3,
      status: EntryStatus.values.asNameMap()[map['status']] ?? EntryStatus.active,
      cancellationUrl: map['cancellationUrl'] as String?,
      notes: map['notes'] as String?,
      logoUrl: map['logoUrl'] as String?,
      createdBy: map['createdBy'] as String? ?? '',
      createdAt: map['createdAt'] is Timestamp
          ? (map['createdAt'] as Timestamp).toDate()
          : null,
      billingDay: (map['billingDay'] as num?)?.toInt(),
    );
  }

  // createdBy and createdAt are added by the service when a doc is created.
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'type': type.name,
      'category': category.name,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': Timestamp.fromDate(endDate),
      'price': price,
      'currency': currency,
      'billingPeriod': billingPeriod.name,
      'reminderDaysBefore': reminderDaysBefore,
      'status': status.name,
      'cancellationUrl': cancellationUrl,
      'notes': notes,
      'logoUrl': logoUrl,
      'billingDay': billingDay,
    };
  }

  static DateTime _toDate(Object? value) =>
      value is Timestamp ? value.toDate() : DateTime.now();

  final String id;
  final String name;
  final EntryType type;
  final SubscriptionCategory category;
  final DateTime startDate;
  final DateTime endDate;
  final double price;
  final String currency;
  final BillingPeriod billingPeriod;
  final int reminderDaysBefore;
  final EntryStatus status;
  final String? cancellationUrl;
  final String? notes;
  final String? logoUrl;
  final String createdBy;
  final DateTime? createdAt;
  final int? billingDay; // original day, so 31 Jan, 28 Feb, 31 Mar works

  int daysLeft([DateTime? today]) {
    final now = today ?? DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    return end.difference(start).inDays;
  }

  String get priceLabel {
    final amount = price == price.roundToDouble()
        ? price.toStringAsFixed(0)
        : price.toStringAsFixed(2);
    return '$currency$amount';
  }

  double get monthlyCost =>
      billingPeriod == BillingPeriod.yearly ? price / 12 : price;

  // Money saved by cancelling, up to today. Every billing date from endDate on
  // that has already passed is one charge avoided, so the total grows each
  // month (or year). Cancelled before endDate: 0 until that date comes.
  // Owner of this calculation: Onat.
  double savedSoFar([DateTime? today]) {
    if (status != EntryStatus.cancelled) return 0;
    final now = today ?? DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);

    var charges = 0;
    while (!_billingDate(charges).isAfter(todayDate)) {
      charges++;
    }
    return charges * price;
  }

  // The next billing date the user will not pay, always after today.
  DateTime nextSavingDate([DateTime? today]) {
    final now = today ?? DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);

    var n = 0;
    while (!_billingDate(n).isAfter(todayDate)) {
      n++;
    }
    return _billingDate(n);
  }

  // The n-th billing date after endDate (n = 0 is endDate itself).
  // Counted from endDate each time, so 31 Jan gives 28 Feb, then 31 Mar.
  DateTime _billingDate(int n) {
    final monthsPerPeriod = billingPeriod == BillingPeriod.yearly ? 12 : 1;
    final first = DateTime(endDate.year, endDate.month + monthsPerPeriod * n, 1);
    final lastDay = DateTime(first.year, first.month + 1, 0).day;
    final wantedDay = billingDay ?? endDate.day;
    final day = wantedDay > lastDay ? lastDay : wantedDay;
    return DateTime(first.year, first.month, day);
  }

  // Moves a passed endDate to the next billing date, today or later.
  Subscription rolledOver([DateTime? today]) {
    final now = today ?? DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);

    var n = 0;
    while (_billingDate(n).isBefore(todayDate)) {
      n++;
    }
    return copyWith(
      endDate: _billingDate(n),
      billingDay: billingDay ?? endDate.day,
    );
  }

  Subscription copyWith({
    String? name,
    EntryType? type,
    SubscriptionCategory? category,
    DateTime? startDate,
    DateTime? endDate,
    double? price,
    String? currency,
    BillingPeriod? billingPeriod,
    int? reminderDaysBefore,
    EntryStatus? status,
    String? cancellationUrl,
    String? notes,
    String? logoUrl,
    int? billingDay,
  }) {
    return Subscription(
      id: id,
      name: name ?? this.name,
      type: type ?? this.type,
      category: category ?? this.category,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      price: price ?? this.price,
      currency: currency ?? this.currency,
      billingPeriod: billingPeriod ?? this.billingPeriod,
      reminderDaysBefore: reminderDaysBefore ?? this.reminderDaysBefore,
      status: status ?? this.status,
      cancellationUrl: cancellationUrl ?? this.cancellationUrl,
      notes: notes ?? this.notes,
      logoUrl: logoUrl ?? this.logoUrl,
      createdBy: createdBy,
      createdAt: createdAt,
      billingDay: billingDay ?? this.billingDay,
    );
  }
}
