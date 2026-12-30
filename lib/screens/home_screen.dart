import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/subscription.dart';
import '../providers/subscription_provider.dart';
import '../routes/app_routes.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/app_button.dart';
import '../widgets/band_card.dart';
import '../widgets/category_filter_row.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/front_card.dart';
import '../widgets/offline_banner.dart';

// Owner: Barkın
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _filterKey = 'home_filter';

  SubscriptionCategory? _filter;
  String? _openId;

  @override
  void initState() {
    super.initState();
    _loadFilter();
  }

  Future<void> _loadFilter() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_filterKey);
    if (!mounted) return;
    setState(() => _filter = SubscriptionCategory.values.asNameMap()[saved]);
  }

  Future<void> _setFilter(SubscriptionCategory? category) async {
    setState(() => _filter = category);
    final prefs = await SharedPreferences.getInstance();
    if (category == null) {
      await prefs.remove(_filterKey);
    } else {
      await prefs.setString(_filterKey, category.name);
    }
  }

  void _openDetail(Subscription s) {
    Navigator.pushNamed(context, AppRoutes.detail, arguments: s.id);
  }

  Future<void> _remove(Subscription s) async {
    final provider = context.read<SubscriptionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showConfirmDialog(
      context,
      title: 'Delete ${s.name}?',
      message: 'It will be removed from your list.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok) return;

    try {
      await provider.remove(s.id).timeout(const Duration(seconds: 8));
      messenger.showSnackBar(SnackBar(content: Text('${s.name} deleted')));
    } on TimeoutException {
      // Firestore keeps the delete on the phone and sends it later.
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            "You're offline. ${s.name} will be deleted when you're back online.",
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not delete. Try again.')),
      );
    }
  }

  Future<void> _addSamples() async {
    final provider = context.read<SubscriptionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await provider.addSampleEntries();
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not add sample entries.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SubscriptionProvider>();
    final entries = provider.upcoming
        .where((s) => _filter == null || s.category == _filter)
        .toList();

    // The open card falls back to the nearest one.
    var openId = entries.isEmpty ? null : entries.first.id;
    if (entries.any((s) => s.id == _openId)) openId = _openId;

    return Scaffold(
      bottomNavigationBar: const AppBottomNav(current: NavTab.home),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Header(
              onProfile: () => Navigator.pushNamed(context, AppRoutes.settings),
            ),
            if (provider.isOffline) const OfflineBanner(),
            CategoryFilterRow(selected: _filter, onChanged: _setFilter),
            const SizedBox(height: AppSpacing.m),
            Expanded(child: _buildBody(provider, entries, openId)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    SubscriptionProvider provider,
    List<Subscription> entries,
    String? openId,
  ) {
    if (provider.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (provider.error != null) {
      return _ErrorState(message: provider.error!, onRetry: provider.retry);
    }
    if (entries.isEmpty) {
      return _EmptyState(
        filtered: _filter != null,
        onAdd: () => Navigator.pushNamed(context, AppRoutes.add),
        onAddSamples: kDebugMode && _filter == null ? _addSamples : null,
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        0,
        AppSpacing.screenPadding,
        AppSpacing.l,
      ),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final s = entries[index];
        if (s.id == openId) {
          return FrontCard(
            entry: s,
            onDetails: () => _openDetail(s),
            onRemove: () => _remove(s),
          );
        }
        final isLast = index == entries.length - 1;
        // A band takes 75% of its height, so the next card covers the rest.
        return Align(
          alignment: Alignment.topCenter,
          heightFactor: isLast ? 1 : 0.75,
          child: BandCard(
            entry: s,
            onTap: () => setState(() => _openId = s.id),
            onRemove: () => _remove(s),
          ),
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.filtered,
    required this.onAdd,
    this.onAddSamples,
  });

  final bool filtered;
  final VoidCallback onAdd;
  final VoidCallback? onAddSamples;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        children: [
          const Icon(
            Icons.inbox_outlined,
            size: 56,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: AppSpacing.m),
          Text(
            filtered ? 'Nothing in this category' : 'Nothing to decide yet',
            style: AppTextStyles.title,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Add a free trial or subscription to start the countdown.',
            style: AppTextStyles.label,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.l),
          AppButton(label: 'Add a trial', onPressed: onAdd),
          if (onAddSamples != null)
            AppButton(
              label: 'Add sample entries',
              style: AppButtonStyle.link,
              onPressed: onAddSamples,
            ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        children: [
          const Icon(Icons.cloud_off, size: 56, color: AppColors.textSecondary),
          const SizedBox(height: AppSpacing.m),
          Text(
            'Something went wrong',
            style: AppTextStyles.title,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(message, style: AppTextStyles.label, textAlign: TextAlign.center),
          const SizedBox(height: AppSpacing.l),
          AppButton(label: 'Try again', onPressed: onRetry),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onProfile});

  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        AppSpacing.l,
        AppSpacing.screenPadding,
        AppSpacing.m,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'CANCELR',
            style: AppTextStyles.screenTitle.copyWith(fontSize: 28),
          ),
          SizedBox(
            width: AppSpacing.minTapTarget,
            height: AppSpacing.minTapTarget,
            child: OutlinedButton(
              onPressed: onProfile,
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.zero,
                shape: const CircleBorder(),
                side: const BorderSide(color: AppColors.outline),
                foregroundColor: AppColors.textPrimary,
              ),
              child: const Icon(Icons.person_outline, size: 22),
            ),
          ),
        ],
      ),
    );
  }
}
