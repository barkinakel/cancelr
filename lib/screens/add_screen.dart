import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/subscription.dart';
import '../providers/subscription_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/subscription_form.dart';
import '../services/draft_service.dart';
// Owner: Zeynep
class AddScreen extends StatelessWidget {
  const AddScreen({super.key});

  // After a valid save: adds the card, shows the "Saved" message, then goes back to Home.
  Future<void> _save(BuildContext context, Subscription entry) async {
    final messenger = ScaffoldMessenger.of(context);

    // If saving to Firestore fails, shows an error and stays on the form.
    try {
      await context
          .read<SubscriptionProvider>()
          .add(entry)
          .timeout(const Duration(seconds: 8));
    } on TimeoutException {
      // No connection: Firestore keeps the card on the phone and sends it
      // when the internet is back, so we don't make the user wait.
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            "You're offline. ${entry.name} will be saved when you're back online.",
          ),
        ),
      );
      if (context.mounted) Navigator.pop(context);
      return;
    } catch (e) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not save the card. Please try again.')),
      );
      return;
    }
    if (!context.mounted) return;

    final days = entry.reminderDaysBefore;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          'SAVED',
          style: AppTextStyles.title.copyWith(color: AppColors.onCard),
        ),
        content: Text(
          "${entry.name} was added. We'll remind you "
              "$days ${days == 1 ? 'day' : 'days'} before it ends.",
          style: AppTextStyles.body.copyWith(color: AppColors.onCard),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              'OK',
              style: AppTextStyles.bodyStrong.copyWith(color: AppColors.onCard),
            ),
          ),
        ],
      ),
    );

    // Back to Home once the dialog is closed.
    if (context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Title and close (X) button. X goes back without saving.
              FormHeader(
                title: 'NEW CARD',
                onClose: () => Navigator.pop(context),
              ),
              const SizedBox(height: AppSpacing.l),
              SubscriptionForm(
                submitLabel: 'Save',
                // Saves what the user has written so far, so it isn't lost.
                onDraftChanged: (draft) => DraftService().save(draft),
                onSubmit: (entry) => _save(context, entry),
              ),
            ],
          ),
        ),
      ),
    );
  }
}