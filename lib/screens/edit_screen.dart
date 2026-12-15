import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/subscription_provider.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_button.dart';
import '../widgets/subscription_form.dart';

// Owner: Zeynep
class EditScreen extends StatelessWidget {
  const EditScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // The id of the card to edit comes from the Detail screen.
    final id = ModalRoute.of(context)!.settings.arguments as String;
    // The card is read from the provider, which keeps the Firestore list.
    final provider = context.watch<SubscriptionProvider>();
    final entry = provider.byId(id);

    return Scaffold(
      body: SafeArea(
        // Scrollable so the form does not overflow on small screens.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Title and close (X) button. X goes back without saving.
              FormHeader(
                title: entry == null
                    ? 'EDIT'
                    : 'EDIT ${entry.name.toUpperCase()}',
                onClose: () => Navigator.pop(context),
              ),
              const SizedBox(height: AppSpacing.l),
              // While the cards are still loading from Firestore, shows a spinner.
              if (entry == null && provider.isLoading)
                const Padding(
                  padding: EdgeInsets.only(top: AppSpacing.xxl),
                  child: Center(child: CircularProgressIndicator()),
                )
              // If loading failed or the card was deleted, explains why and offers a way back.
              else if (entry == null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      provider.error ??
                          'This card no longer exists. It may have been deleted.',
                      style: AppTextStyles.body,
                    ),
                    const SizedBox(height: AppSpacing.l),
                    if (provider.error != null) ...[
                      AppButton(label: 'Try again', onPressed: provider.retry),
                      const SizedBox(height: AppSpacing.s),
                    ],
                    AppButton(
                      label: 'Back',
                      style: AppButtonStyle.secondary,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                )
              else
              // Same form as Add, but it opens filled with the card's info.
                SubscriptionForm(
                  initial: entry,
                  submitLabel: 'Save changes',
                  // After a valid save: updates the card, shows a short message, goes back.
                  onSubmit: (updated) async {
                    final messenger = ScaffoldMessenger.of(context);
                    // If saving fails, shows an error and stays on the form.
                    try {
                      await provider
                          .update(updated)
                          .timeout(const Duration(seconds: 8));
                    } on TimeoutException {
                      // No connection: Firestore keeps the change and sends it later.
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text(
                            "You're offline. Changes will be saved when you're back online.",
                          ),
                        ),
                      );
                      if (context.mounted) Navigator.pop(context);
                      return;
                    } catch (e) {
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Could not save changes. Please try again.'),
                        ),
                      );
                      return;
                    }
                    if (!context.mounted) return;
                    messenger.showSnackBar(
                      const SnackBar(content: Text('Changes saved')),
                    );
                    Navigator.pop(context);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}