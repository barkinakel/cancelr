import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/subscription.dart';
import '../providers/subscription_provider.dart';
import '../routes/app_routes.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/date_utils.dart';
import '../utils/money.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/app_button.dart';

// Owner: Onat
// Reads the user's entries from SubscriptionProvider. The provider listens to
// Firestore, so the totals update by themselves after any add, edit or delete.
class SummaryScreen extends StatelessWidget {
  const SummaryScreen({super.key});

  // Monthly cost of every entry still on Home, added up per category.
  // Yearly prices count as price / 12 (see Subscription.monthlyCost).
  Map<SubscriptionCategory, double> _totalsByCategory(List<Subscription> entries) {
    final totals = <SubscriptionCategory, double>{};
    for (final entry in entries) {
      totals[entry.category] = (totals[entry.category] ?? 0) + entry.monthlyCost;
    }
    return totals;
  }

  @override
  Widget build(BuildContext context) {
    // watch: rebuild whenever the list changes in Firestore.
    final provider = context.watch<SubscriptionProvider>();

    return Scaffold(
      bottomNavigationBar: const AppBottomNav(current: NavTab.summary),
      body: SafeArea(child: _buildBody(context, provider)),
    );
  }

  Widget _buildBody(BuildContext context, SubscriptionProvider provider) {
    // Loading: the list has not arrived from Firestore yet.
    if (provider.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Error: loading failed, for example no connection.
    final error = provider.error;
    if (error != null) {
      return _MessageState(
        message: error,
        actionLabel: 'Try again',
        onAction: provider.retry,
      );
    }

    final totals = _totalsByCategory(provider.upcoming);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: [
        Text('You pay each month', style: AppTextStyles.label),
        // FittedBox shrinks the big amount if it does not fit the width.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            formatMoney(provider.monthlyTotal),
            style: AppTextStyles.amount,
          ),
        ),
        const SizedBox(height: AppSpacing.l),
        // Empty: nothing active yet.
        if (totals.isEmpty)
          Text(
            'Nothing to pay yet. Add a trial or subscription with +.',
            style: AppTextStyles.body,
          )
        else
          // One band per category, stacked like the cards on Home.
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
            child: Column(
              children: [
                for (final category in SubscriptionCategory.values)
                  if (totals[category] != null)
                    _CategoryBand(category: category, amount: totals[category]!),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.l),
        _SavedCard(
          amount: provider.savedTotal,
          next: provider.nextSaving,
          // No refresh needed when coming back: the provider updates this screen.
          onSeeHistory: () => Navigator.pushNamed(context, AppRoutes.history),
        ),
      ],
    );
  }
}

// Centered message with a button, used for the error state.
class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, style: AppTextStyles.body, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.l),
            AppButton(
              label: actionLabel,
              style: AppButtonStyle.secondary,
              onPressed: onAction,
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryBand extends StatelessWidget {
  const _CategoryBand({required this.category, required this.amount});

  final SubscriptionCategory category;
  final double amount;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: category.color,
      padding: const EdgeInsets.all(AppSpacing.l),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // scaleDown shrinks a long label on big fonts instead of breaking the word.
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(category.label, style: AppTextStyles.cardTitle),
            ),
          ),
          const SizedBox(width: AppSpacing.m),
          Text(formatMoney(amount), style: AppTextStyles.bandNumber),
        ],
      ),
    );
  }
}

class _SavedCard extends StatelessWidget {
  const _SavedCard({
    required this.amount,
    required this.next,
    required this.onSeeHistory,
  });

  final double amount;
  final Subscription? next;
  final VoidCallback onSeeHistory;

  @override
  Widget build(BuildContext context) {
    final next = this.next;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.l, AppSpacing.s, AppSpacing.l, AppSpacing.s,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: AppSpacing.s),
                Text('Saved so far', style: AppTextStyles.title),
                if (next != null)
                  Text(
                    'Next: ${next.priceLabel} on ${longDate(next.nextSavingDate())}',
                    style: AppTextStyles.label,
                  ),
                AppButton(
                  label: 'See history',
                  style: AppButtonStyle.link,
                  onPressed: onSeeHistory,
                ),
              ],
            ),
          ),
          Text(
            formatMoney(amount),
            style: AppTextStyles.bandNumber.copyWith(color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }
}