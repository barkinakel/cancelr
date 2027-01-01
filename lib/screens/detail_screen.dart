import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/subscription.dart';
import '../providers/subscription_provider.dart';
import '../routes/app_routes.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/date_utils.dart';
import '../widgets/app_button.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/offline_banner.dart';
import '../widgets/service_logo.dart';

// Owner: Onat
// Reads one entry from SubscriptionProvider and writes changes through it.
// The provider listens to Firestore, so Home, Summary and History update by themselves.
class DetailScreen extends StatelessWidget {
  const DetailScreen({super.key});

  // "I cancelled it": the entry moves to History.
  void _markCancelled(BuildContext context, Subscription entry) {
    final provider = context.read<SubscriptionProvider>();
    _closeAndSave(
      context,
      () => provider.markCancelled(entry.id),
      "${entry.name} cancelled. You'll save ${entry.priceLabel} on "
      '${longDate(entry.nextSavingDate())}',
    );
  }

  // "Keep it": it becomes a subscription, and a passed date rolls over
  // to the next billing date.
  void _keep(BuildContext context, Subscription entry) {
    final provider = context.read<SubscriptionProvider>();
    final kept = entry.rolledOver().copyWith(
      status: EntryStatus.kept,
      type: EntryType.subscription,
    );
    _closeAndSave(
      context,
      () => provider.update(kept),
      'Keeping ${entry.name}',
    );
  }

  Future<void> _delete(BuildContext context, Subscription entry) async {
    final provider = context.read<SubscriptionProvider>();
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete ${entry.name}?',
      message: 'This entry and its reminder will be removed.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    // The screen may have closed while the dialog was open.
    if (!confirmed || !context.mounted) return;
    _closeAndSave(
      context,
      () => provider.remove(entry.id),
      '${entry.name} deleted',
      // Undo saves the same data again, so the entry comes back everywhere.
      onUndo: () => provider.add(entry),
    );
  }

  // Closes Detail right away, then saves.
  // Online: the message shows when the server confirms, or an error if it fails.
  // Offline: Firestore keeps the change on the phone, but the Future only
  // finishes once the server confirms, so we don't wait for it (issue #18).
  Future<void> _closeAndSave(
    BuildContext context,
    Future<void> Function() save,
    String doneMessage, {
    Future<void> Function()? onUndo,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final offline = context.read<SubscriptionProvider>().isOffline;
    Navigator.pop(context);

    const errorMessage = SnackBar(
      content: Text(
        'Could not save the change. Check your connection and try again.',
      ),
    );

    // The same message both ways; only deletes pass onUndo, so only they get Undo.
    SnackBar doneSnackBar(String text) => SnackBar(
      content: Text(text),
      persist: false, // closes by itself even with the Undo button
      action: onUndo == null
          ? null
          : SnackBarAction(
              label: 'Undo',
              textColor: AppColors.errorBorder,
              onPressed: () async {
                try {
                  await onUndo();
                } catch (_) {
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Could not undo. Try again.')),
                  );
                }
              },
            ),
    );

    if (offline) {
      messenger.showSnackBar(
        doneSnackBar(
          "$doneMessage\nSaved on this phone. It will sync when you're back online.",
        ),
      );
      // Still catch a real failure, for example a rule that refuses the write.
      save().catchError((_) {
        messenger.showSnackBar(errorMessage);
      });
      return;
    }

    try {
      await save();
      messenger.showSnackBar(doneSnackBar(doneMessage));
    } catch (_) {
      messenger.showSnackBar(errorMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Home opens this screen with the entry's id as the argument.
    final id = ModalRoute.of(context)!.settings.arguments as String;
    // watch: this screen rebuilds whenever the entry changes in Firestore.
    final provider = context.watch<SubscriptionProvider>();
    // Loading: the list has not arrived from Firestore yet.
    if (provider.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final entry = provider.byId(id);
    // Missing (or a loading error): for example deleted on another device.
    if (entry == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: Text(
              provider.error ?? 'This entry no longer exists.',
              style: AppTextStyles.body,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      bottomNavigationBar: _DetailActions(
        isCancelled: entry.status == EntryStatus.cancelled,
        onCancelled: () => _markCancelled(context, entry),
        onKeep: () => _keep(context, entry),
        onDelete: () => _delete(context, entry),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DetailHeader(
              entry: entry,
              onBack: () => Navigator.pop(context),
              // No refresh needed after Edit: the provider updates this screen.
              onEdit: () =>
                  Navigator.pushNamed(context, AppRoutes.edit, arguments: id),
            ),
            // Offline: the entry shown is the copy saved on the phone.
            if (provider.isOffline) ...[
              const SizedBox(height: AppSpacing.m),
              const OfflineBanner(),
            ],
            Padding(
              padding: const EdgeInsets.all(AppSpacing.screenPadding),
              child: _DetailInfo(entry: entry),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailHeader extends StatelessWidget {
  const _DetailHeader({
    required this.entry,
    required this.onBack,
    required this.onEdit,
  });

  final Subscription entry;
  final VoidCallback onBack;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final days = entry.daysLeft();
    final shownDays = days < 0 ? 0 : days;
    final dayWord = shownDays == 1 ? 'DAY' : 'DAYS';
    // A trial whose date has passed may already have charged the user:
    // say so instead of "0 days left" (issue #20).
    final passed = days < 0 && entry.status != EntryStatus.cancelled;
    final onCardBold = AppTextStyles.bodyStrong.copyWith(
      color: AppColors.onCard,
    );

    return Container(
      decoration: BoxDecoration(
        color: entry.category.color,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(AppSpacing.radiusCard),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.s,
            AppSpacing.s,
            AppSpacing.s,
            AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    onPressed: onBack,
                    icon: const Icon(Icons.arrow_back, color: AppColors.onCard),
                    label: Text('Back', style: onCardBold),
                  ),
                  TextButton(
                    onPressed: onEdit,
                    child: Text('Edit', style: onCardBold),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: AppSpacing.s),
                    ServiceLogo(name: entry.name, url: entry.logoUrl, size: 48),

                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text('$shownDays', style: AppTextStyles.countdown),
                    ),
                    Text(
                      passed
                          ? 'CHARGED? DECIDE'
                          : '$dayWord LEFT ON ${entry.name.toUpperCase()}',
                      style: AppTextStyles.displayLabel,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                                            entry.status == EntryStatus.cancelled
                          ? "You'll save ${entry.priceLabel} on ${longDate(entry.nextSavingDate())}"
                          : passed
                              ? "The ${entry.priceLabel} charge was due on ${_formatDate(entry.endDate)}. Did you cancel in time?"
                              : "You'll pay ${entry.priceLabel} on ${_formatDate(entry.endDate)}",
                      style: AppTextStyles.body.copyWith(
                        color: AppColors.onCard,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailInfo extends StatelessWidget {
  const _DetailInfo({required this.entry});

  final Subscription entry;

  @override
  Widget build(BuildContext context) {
    final url = entry.cancellationUrl;
    final notes = entry.notes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InfoRow(
          label: 'Type',
          value: '${entry.type.label} · ${entry.category.label}',
        ),
        _InfoRow(
          label: 'Price',
          value: '${entry.priceLabel} · ${entry.billingPeriod.label}',
        ),
        _InfoRow(label: 'Started', value: _formatDate(entry.startDate)),
        _InfoRow(
          label: 'Reminder',
          value: '${entry.reminderDaysBefore} days before',
        ),
        if (notes != null && notes.isNotEmpty)
          _InfoRow(label: 'Notes', value: notes),
        if (url != null) ...[
          const SizedBox(height: AppSpacing.s),
          Center(
            child: AppButton(
              label: 'Go to cancellation page',
              style: AppButtonStyle.link,
              onPressed: () =>
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(url))),
            ),
          ),
        ],
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTextStyles.label),
          const SizedBox(width: AppSpacing.l),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.bodyStrong,
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailActions extends StatelessWidget {
  const _DetailActions({
    required this.isCancelled,
    required this.onCancelled,
    required this.onKeep,
    required this.onDelete,
  });

  final bool isCancelled;
  final VoidCallback onCancelled;
  final VoidCallback onKeep;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          AppSpacing.s,
          AppSpacing.screenPadding,
          AppSpacing.l,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isCancelled) ...[
              AppButton(label: 'I cancelled it', onPressed: onCancelled),
              const SizedBox(height: AppSpacing.s),
            ],
            Row(
              children: [
                if (!isCancelled) ...[
                  Expanded(
                    child: AppButton(
                      label: 'Keep it',
                      style: AppButtonStyle.secondary,
                      onPressed: onKeep,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s),
                ],
                Expanded(
                  child: AppButton(
                    label: 'Delete',
                    style: AppButtonStyle.danger,
                    onPressed: onDelete,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _formatDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}
