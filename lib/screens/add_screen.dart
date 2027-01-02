import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/subscription.dart';
import '../providers/auth_provider.dart';
import '../providers/subscription_provider.dart';
import '../services/draft_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/subscription_form.dart';

// Owner: Zeynep
class AddScreen extends StatefulWidget {
  const AddScreen({super.key});

  @override
  State<AddScreen> createState() => _AddScreenState();
}

class _AddScreenState extends State<AddScreen> {
  // Each user's draft is saved separately, using the signed-in user's id.
  late final DraftService _drafts;

  // The unsaved draft from an earlier visit, loaded when the screen opens.
  Map<String, dynamic>? _draft;
  bool _loadingDraft = true;

  // True while the card is being sent to Firestore.
  // The screen can't be closed during this time.
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _drafts = DraftService(context.read<AuthProvider>().uid);
    _loadDraft();
  }

  // Loads the saved draft. If there is one, tells the user it was brought back.
  Future<void> _loadDraft() async {
    final draft = await _drafts.load();
    if (!mounted) return;
    setState(() {
      _draft = draft;
      _loadingDraft = false;
    });
    if (draft != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your unsaved card was brought back.')),
      );
    }
  }

  // After a valid save: adds the card, shows the "Saved" message, then goes back to Home.
  Future<void> _save(Subscription entry) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);

    // If saving to Firestore fails, shows an error and stays on the form.
    // The draft is kept in that case, so nothing the user wrote is lost.
    try {
      await context
          .read<SubscriptionProvider>()
          .add(entry)
          .timeout(const Duration(seconds: 8));
    } on TimeoutException {
      // No connection: Firestore keeps the card on the phone and sends it
      // when the internet is back, so we don't make the user wait.
      await _drafts.clear();
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            "You're offline. ${entry.name} will be saved when you're back online.",
          ),
        ),
      );
      Navigator.pop(context);
      return;
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not save the card. Please try again.')),
      );
      return;
    }

    // The card is saved, so the draft isn't needed anymore.
    await _drafts.clear();
    if (!mounted) return;
    setState(() => _saving = false);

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
    if (mounted) Navigator.pop(context);
  }

  // The user closed the form on purpose, so the draft is deleted too.
  // Does nothing while the card is being saved.
  Future<void> _close() async {
    if (_saving) return;
    await _drafts.clear();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    // Blocks the phone's back button / back gesture while saving.
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Title and close (X) button. X goes back without saving.
                FormHeader(
                  title: 'NEW CARD',
                  onClose: _close,
                ),
                const SizedBox(height: AppSpacing.l),
                // While the draft is being read from the phone, shows a spinner.
                if (_loadingDraft)
                  const Padding(
                    padding: EdgeInsets.only(top: AppSpacing.xxl),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  SubscriptionForm(
                    submitLabel: 'Save',
                    // Opens with the unsaved draft, if there is one.
                    draft: _draft,
                    // Saves what the user has written so far, so it isn't lost.
                    onDraftChanged: _drafts.save,
                    onSubmit: _save,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}