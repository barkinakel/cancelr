import 'package:material_ui/material_ui.dart';

import '../models/subscription.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'app_button.dart';
import 'app_text_field.dart';

// Owner: Zeynep
// Shared form for the Add and Edit screens.
class SubscriptionForm extends StatefulWidget {
  const SubscriptionForm({
    super.key,
    this.initial,
    this.draft,
    this.onDraftChanged,
    required this.submitLabel,
    required this.onSubmit,
  });

  // Null when adding a new entry, filled when editing.
  final Subscription? initial;
  // An unsaved draft from an earlier visit. If given, the form opens with it.
  final Map<String, dynamic>? draft;
  // Called with the current form values every time the user changes something.
  final void Function(Map<String, dynamic> draft)? onDraftChanged;
  final String submitLabel;
  final Future<void> Function(Subscription entry) onSubmit;

  @override
  State<SubscriptionForm> createState() => _SubscriptionFormState();
}

class _SubscriptionFormState extends State<SubscriptionForm> {
  final _formKey = GlobalKey<FormState>();
  bool _submitted = false;

  // True while the card is being saved, so Save can't be pressed twice.
  bool _saving = false;

  late final TextEditingController _nameController;
  late final TextEditingController _priceController;
  late final TextEditingController _startController;
  late final TextEditingController _endController;
  late final TextEditingController _linkController;
  late final TextEditingController _notesController;

  late SubscriptionCategory _category;
  late EntryType _type;
  late BillingPeriod _billing;
  late int _reminderDays;
  late DateTime _startDate;
  late DateTime _endDate;

  @override
  void initState() {
    super.initState();
    // In Edit screen the form opens filled with the card's info. In Add screen it opens empty.
    final initial = widget.initial;
    final today = DateTime.now();

    _category = initial?.category ?? SubscriptionCategory.entertainment;
    _type = initial?.type ?? EntryType.freeTrial;
    _billing = initial?.billingPeriod ?? BillingPeriod.monthly;
    _reminderDays = initial?.reminderDaysBefore ?? 3;
    _startDate =
        initial?.startDate ?? DateTime(today.year, today.month, today.day);
    _endDate = initial?.endDate ?? _startDate.add(const Duration(days: 30));

    _nameController = TextEditingController(text: initial?.name ?? '');
    _priceController = TextEditingController(
      text: initial == null ? '' : _formatPrice(initial.price),
    );
    _startController = TextEditingController(text: _formatDate(_startDate));
    _endController = TextEditingController(text: _formatDate(_endDate));
    _linkController =
        TextEditingController(text: initial?.cancellationUrl ?? '');
    _notesController = TextEditingController(text: initial?.notes ?? '');

    // If there is an unsaved draft, the form opens with what was written before.
    final draft = widget.draft;
    if (draft != null) _applyDraft(draft);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _startController.dispose();
    _endController.dispose();
    _linkController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  //  helpers
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  String _formatDate(DateTime date) =>
      '${date.day} ${_months[date.month - 1]} ${date.year}';
  String _formatPrice(double price) => price == price.roundToDouble()
      ? price.toStringAsFixed(0)
      : price.toStringAsFixed(2);
  double? _parsePrice(String? text) =>
      double.tryParse((text ?? '').trim().replaceAll(',', '.'));
  // Unique id for a new card, made from the current time.
  String _newId() => DateTime.now().microsecondsSinceEpoch.toString();
  List<int> get _reminderOptions => {1, 3, 7, _reminderDays}.toList()..sort();

  // Fills the form from a saved draft. Missing or wrong values are skipped,
  // so an old or broken draft can't crash the form.
  void _applyDraft(Map<String, dynamic> draft) {
    final name = draft['name'];
    if (name is String) _nameController.text = name;
    final price = draft['price'];
    if (price is String) _priceController.text = price;
    final link = draft['link'];
    if (link is String) _linkController.text = link;
    final notes = draft['notes'];
    if (notes is String) _notesController.text = notes;

    _category =
        SubscriptionCategory.values.asNameMap()[draft['category']] ?? _category;
    _type = EntryType.values.asNameMap()[draft['type']] ?? _type;
    _billing = BillingPeriod.values.asNameMap()[draft['billing']] ?? _billing;
    final days = draft['reminderDays'];
    if (days is int) _reminderDays = days;

    final start = DateTime.tryParse('${draft['startDate']}');
    if (start != null) {
      _startDate = start;
      _startController.text = _formatDate(start);
    }
    final end = DateTime.tryParse('${draft['endDate']}');
    if (end != null) {
      _endDate = end;
      _endController.text = _formatDate(end);
    }
  }

  // Puts what is written in the form into a simple map, so it can be saved as a draft.
  Map<String, dynamic> _toDraft() => {
    'name': _nameController.text,
    'price': _priceController.text,
    'link': _linkController.text,
    'notes': _notesController.text,
    'category': _category.name,
    'type': _type.name,
    'billing': _billing.name,
    'reminderDays': _reminderDays,
    'startDate': _startDate.toIso8601String(),
    'endDate': _endDate.toIso8601String(),
  };

  // Tells the screen that the form changed, so it can save the draft.
  void _notifyDraft() => widget.onDraftChanged?.call(_toDraft());

  // When a date field is tapped, opens a calendar to pick the date.
  Future<void> _pickDate({required bool isStart}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _endDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;

    setState(() {
      if (isStart) {
        _startDate = picked;
        _startController.text = _formatDate(picked);
      } else {
        _endDate = picked;
        _endController.text = _formatDate(picked);
      }
    });
    _notifyDraft();
  }

  // validators

  // If the service name is empty, shows an error under the field.
  String? _validateName(String? value) {
    if (value == null || value.trim().isEmpty) return 'Enter a service name';
    return null;
  }

  // If the price is empty, not a number or 0, shows an error.
  String? _validatePrice(String? value) {
    if (value == null || value.trim().isEmpty) return 'Enter a price';
    final price = _parsePrice(value);
    if (price == null || price <= 0) return 'Enter a valid price';
    return null;
  }

  // If the end date is before the start date, shows an error.
  String? _validateEndDate(String? _) {
    if (!_endDate.isAfter(_startDate)) return 'Invalid end date';
    return null;
  }

  // Link is optional, but if written it must start with https://
  String? _validateLink(String? value) {
    final link = (value ?? '').trim();
    if (link.isEmpty) return null; // optional field
    if (!link.startsWith('http://') && !link.startsWith('https://')) {
      return 'Start with https://';
    }
    return null;
  }

  //  submit

  // When Save is pressed checks all fields and if there are no errors creates the card.
  Future<void> _submit() async {
    setState(() => _submitted = true);
    if (!_formKey.currentState!.validate()) return;

    final link = _linkController.text.trim();
    final notes = _notesController.text.trim();

    final entry = Subscription(
      id: widget.initial?.id ?? _newId(),
      name: _nameController.text.trim(),
      type: _type,
      category: _category,
      startDate: _startDate,
      endDate: _endDate,
      price: _parsePrice(_priceController.text)!,
      currency: widget.initial?.currency ?? r'$',
      billingPeriod: _billing,
      reminderDaysBefore: _reminderDays,
      status: widget.initial?.status ?? EntryStatus.active,
      cancellationUrl: link.isEmpty ? null : link,
      notes: notes.isEmpty ? null : notes,
      logoUrl: widget.initial?.logoUrl,
      // A new end date also sets a new billing day.
      billingDay: _endDate == widget.initial?.endDate
          ? widget.initial?.billingDay
          : null,
    );

    // Locks the Save button until saving to Firestore is finished.
    setState(() => _saving = true);
    try {
      await widget.onSubmit(entry);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // UI
  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      autovalidateMode: _submitted
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      // Every time a text field changes, the draft is updated.
      onChanged: _notifyDraft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Category sets the card color', style: AppTextStyles.label),
          const SizedBox(height: AppSpacing.s),
          // Category buttons: the selected one takes the category color.
          Row(
            children: [
              for (final category in SubscriptionCategory.values) ...[
                Expanded(
                  child: _ChoiceChip(
                    label: category.label,
                    selected: _category == category,
                    selectedColor: category.color,
                    onTap: () {
                      setState(() => _category = category);
                      _notifyDraft();
                    },
                  ),
                ),
                if (category != SubscriptionCategory.values.last)
                  const SizedBox(width: AppSpacing.s),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          // Choose Free trial or Subscription.
          Row(
            children: [
              for (final type in EntryType.values) ...[
                Expanded(
                  child: _ChoiceChip(
                    label: type.label,
                    selected: _type == type,
                    selectedColor: AppColors.textPrimary,
                    onTap: () {
                      setState(() => _type = type);
                      _notifyDraft();
                    },
                  ),
                ),
                if (type != EntryType.values.last)
                  const SizedBox(width: AppSpacing.s),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.l),
          // Service name field (required).
          // The keyboard's Next button goes to the next text field.
          AppTextField(
            label: 'Service name',
            hint: 'Enter a service name',
            controller: _nameController,
            validator: _validateName,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: AppSpacing.m),
          // Start and end date fields. Tapping opens the calendar.
          // ExcludeFocus makes the Next button skip them, since you can't type in them.
          ExcludeFocus(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppTextField(
                    label: 'Start date',
                    controller: _startController,
                    readOnly: true,
                    onTap: () => _pickDate(isStart: true),
                  ),
                ),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: AppTextField(
                    label: 'End date',
                    controller: _endController,
                    readOnly: true,
                    onTap: () => _pickDate(isStart: false),
                    validator: _validateEndDate,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          // Price field and billing period (Monthly / Yearly).
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AppTextField(
                  label: r'Price ($)',
                  hint: '15.00',
                  controller: _priceController,
                  keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
                  validator: _validatePrice,
                  textInputAction: TextInputAction.next,
                ),
              ),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                // Skipped by the Next button too, it is opened by tapping.
                child: ExcludeFocus(
                  child: _LabeledField(
                    label: 'Billing',
                    child: DropdownButtonFormField<BillingPeriod>(
                      initialValue: _billing,
                      isExpanded: true,
                      dropdownColor: AppColors.surface,
                      style: AppTextStyles.body,
                      items: [
                        for (final period in BillingPeriod.values)
                          DropdownMenuItem(
                            value: period,
                            child: Text(period.label),
                          ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => _billing = value);
                        _notifyDraft();
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          // How many days before to remind, and the cancellation link.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                // Skipped by the Next button too, it is opened by tapping.
                child: ExcludeFocus(
                  child: _LabeledField(
                    label: 'Remind me',
                    child: DropdownButtonFormField<int>(
                      initialValue: _reminderDays,
                      isExpanded: true,
                      dropdownColor: AppColors.surface,
                      style: AppTextStyles.body,
                      items: [
                        for (final days in _reminderOptions)
                          DropdownMenuItem(
                            value: days,
                            child: Text(
                              '$days ${days == 1 ? 'day' : 'days'} before',
                            ),
                          ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => _reminderDays = value);
                        _notifyDraft();
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                child: AppTextField(
                  label: 'Cancellation link',
                  hint: 'https://',
                  controller: _linkController,
                  keyboardType: TextInputType.url,
                  validator: _validateLink,
                  textInputAction: TextInputAction.next,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          // Optional notes. It is the last field, so the keyboard shows Done.
          AppTextField(
            label: 'Notes (optional)',
            hint: 'Add a note',
            controller: _notesController,
            textInputAction: TextInputAction.done,
          ),
          const SizedBox(height: AppSpacing.xl),
          // Save button ("Save" in Add, "Save changes" in Edit).
          // Shows "Saving..." and can't be pressed while saving.
          AppButton(
            label: _saving ? 'Saving...' : widget.submitLabel,
            onPressed: _saving ? null : _submit,
          ),
        ],
      ),
    );
  }
}

// Title row with a close button, used at the top of Add and Edit.
class FormHeader extends StatelessWidget {
  const FormHeader({super.key, required this.title, required this.onClose});

  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            title,
            style: AppTextStyles.screenTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        IconButton(
          onPressed: onClose,
          icon: const Icon(Icons.close),
          color: AppColors.textPrimary,
          tooltip: 'Close',
        ),
      ],
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.selectedColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color selectedColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusField),
      child: Container(
        height: AppSpacing.minTapTarget,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s),
        decoration: BoxDecoration(
          color: selected ? selectedColor : AppColors.background,
          borderRadius: BorderRadius.circular(AppSpacing.radiusField),
          border: Border.all(
            color: selected ? selectedColor : AppColors.outline,
          ),
        ),
        // scaleDown keeps long labels from overflowing on small phones
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: AppTextStyles.bodyStrong.copyWith(
              color: selected ? AppColors.onCard : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.xs),
        child,
      ],
    );
  }
}