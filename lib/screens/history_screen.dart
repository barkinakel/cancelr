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
import '../widgets/app_button.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/service_logo.dart';

// Owner: Onat
// Lists the cancelled entries from SubscriptionProvider and deletes through it.
// The provider listens to Firestore, so the list updates by itself.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  // × on a card: ask first, then delete the entry from Firestore.
  Future<void> _remove(BuildContext context, Subscription entry) async {
    // Taken before any await, so no context is used after the dialog.
    final provider = context.read<SubscriptionProvider>();
    final messenger = ScaffoldMessenger.of(context);

    final confirmed = await showConfirmDialog(
      context,
      title: 'Remove ${entry.name}?',
      message: 'It will be removed from your history and no longer counted in your savings.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!confirmed) return;

    try {
      await provider.remove(entry.id);
      messenger.showSnackBar(
        SnackBar(
          content: Text('${entry.name} removed from history'),
          persist: false, // closes by itself even with the Undo button
          action: SnackBarAction(
            label: 'Undo',
            textColor: AppColors.errorBorder,
            // Saves the same data again, so it comes back as cancelled.
            onPressed: () async {
              try {
                await provider.add(entry);
              } catch (_) {
                messenger.showSnackBar(
                  const SnackBar(content: Text('Could not undo. Try again.')),
                );
              }
            },
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not remove it. Check your connection and try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // watch: rebuild whenever the list changes in Firestore.
    final provider = context.watch<SubscriptionProvider>();

    return Scaffold(
      appBar: AppBar(), // shows the back arrow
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
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error, style: AppTextStyles.body, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.l),
              AppButton(
                label: 'Try again',
                style: AppButtonStyle.secondary,
                onPressed: provider.retry,
              ),
            ],
          ),
        ),
      );
    }

    final cancelled = provider.cancelled; // newest first
    final next = provider.nextSaving;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: [
        Text('HISTORY', style: AppTextStyles.screenTitle),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'You saved ${formatMoney(provider.savedTotal)} by cancelling on time',
          style: AppTextStyles.label,
        ),
        if (next != null)
          Text(
            'Next: ${next.priceLabel} on ${longDate(next.nextSavingDate())}',
            style: AppTextStyles.label,
          ),
        const SizedBox(height: AppSpacing.l),
        // Empty: nothing cancelled yet.
        if (cancelled.isEmpty)
          Text(
            'Nothing cancelled yet. Entries you mark as cancelled on Detail show up here.',
            style: AppTextStyles.body,
          ),
        for (final entry in cancelled) ...[
          _HistoryCard(
            entry: entry,
            onTap: () => Navigator.pushNamed(context, AppRoutes.detail, arguments: entry.id),
            onRemove: () => _remove(context, entry),
          ),
          const SizedBox(height: AppSpacing.s),
        ],
      ],
    );
  }
}

// One cancelled entry, shown as a Card in its category color.
class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.entry,
    required this.onTap,
    required this.onRemove,
  });

  final Subscription entry;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final saved = entry.savedSoFar();

    return Card(
      color: entry.category.color,
      clipBehavior: Clip.antiAlias, // keeps the tap ripple inside the rounded corners
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.l, AppSpacing.l, AppSpacing.xs, AppSpacing.l,
          ),
          child: Row(
            children: [
              ServiceLogo(name: entry.name, url: entry.logoUrl),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.name,
                      style: AppTextStyles.cardTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      // Nothing saved yet: show when the first saving comes.
                      saved == 0
                          ? "You'll save ${entry.priceLabel} on ${longDate(entry.nextSavingDate())}"
                          : 'Cancelled · saved ${formatMoney(saved)} so far',
                      style: AppTextStyles.body.copyWith(color: AppColors.onCard),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onRemove,
                tooltip: 'Remove ${entry.name}',
                icon: const Icon(Icons.close, color: AppColors.onCard),
              ),
            ],
          ),
        ),
      ),
    );
  }
}