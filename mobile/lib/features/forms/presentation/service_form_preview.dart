import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../data/form_schema_api.dart';
import '../data/order_draft_api.dart';

class ServiceFormEntry extends StatefulWidget {
  const ServiceFormEntry({
    super.key,
    required this.serviceId,
    this.api,
    this.draftApi,
  });

  final int serviceId;
  final ServiceFormApi? api;
  final ServiceOrderDraftApi? draftApi;

  @override
  State<ServiceFormEntry> createState() => _ServiceFormEntryState();
}

class _ServiceFormEntryState extends State<ServiceFormEntry> {
  late final ServiceFormApi _api = widget.api ?? ServiceFormApi();
  late final ServiceOrderDraftApi _draftApi =
      widget.draftApi ?? ServiceOrderDraftApi();
  late Future<ServiceFormSchema?> _future;
  bool _opening = false;

  Future<void> _open(ServiceFormSchema schema) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final existing = await _draftApi.getForService(widget.serviceId);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ServiceFormPreview(
            schema: existing?.schema ?? schema,
            draftApi: _draftApi,
            existingDraft: existing,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is DraftOrderFailure
                ? error.message
                : 'تعذر فتح النموذج. حاول مجددًا.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _future = _api.getPublished(widget.serviceId);
  }

  void _retry() {
    setState(() => _future = _api.getPublished(widget.serviceId));
  }

  @override
  void dispose() {
    if (widget.api == null) _api.dispose();
    if (widget.draftApi == null) _draftApi.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ServiceFormSchema?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.softWhite,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.oatmeal),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  snapshot.error.toString(),
                  style: const TextStyle(color: AppColors.truffleTrouble),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _retry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('إعادة المحاولة'),
                ),
              ],
            ),
          );
        }
        final schema = snapshot.data;
        if (schema == null) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.softWhite,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.oatmeal),
            ),
            child: const Text(
              'سيتم توفير متطلبات هذه الخدمة قريبًا.',
              style: TextStyle(color: AppColors.blueFantastic, height: 1.7),
            ),
          );
        }
        return FilledButton.icon(
          onPressed: _opening ? null : () => _open(schema),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.blueFantastic,
            foregroundColor: AppColors.softWhite,
            minimumSize: const Size.fromHeight(54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          icon: _opening
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.softWhite,
                  ),
                )
              : const Icon(Icons.dynamic_form_rounded),
          label: const Text('فتح نموذج المتطلبات'),
        );
      },
    );
  }
}

class ServiceFormPreview extends StatefulWidget {
  const ServiceFormPreview({
    super.key,
    required this.schema,
    required this.draftApi,
    this.existingDraft,
  });

  final ServiceFormSchema schema;
  final ServiceOrderDraftApi draftApi;
  final ServiceOrderDraft? existingDraft;

  @override
  State<ServiceFormPreview> createState() => _ServiceFormPreviewState();
}

class _ServiceFormPreviewState extends State<ServiceFormPreview> {
  final _formKey = GlobalKey<FormState>();
  late Map<String, dynamic> _answers;
  ServiceOrderDraft? _draft;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _draft = widget.existingDraft;
    _answers = Map<String, dynamic>.from(widget.existingDraft?.answers ?? {});
  }

  void _record(String key, dynamic value) {
    if (value == null) {
      _answers.remove(key);
    } else {
      _answers[key] = value;
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final draft =
          _draft ?? await widget.draftApi.start(widget.schema.serviceId);
      if (draft.schema.version != widget.schema.version ||
          draft.serviceId != widget.schema.serviceId) {
        throw const DraftOrderFailure(
          'تم تحديث النموذج. أعد فتح الخدمة لمتابعة طلبك.',
        );
      }
      final saved = await widget.draftApi.save(
        draft.id,
        Map<String, dynamic>.from(_answers),
      );
      _draft = saved;
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تم حفظ المسودة بنجاح.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is DraftOrderFailure
                ? error.message
                : 'تعذر حفظ المسودة. حاول مرة أخرى.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى استكمال الحقول المطلوبة قبل تقديم الطلب.'),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تأكيد تقديم الطلب'),
        content: const Text(
          'هل أنت متأكد من تقديم الطلب؟ بعد الإرسال لن تتمكن من تعديل هذه النسخة من الطلب.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('تأكيد الإرسال'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    setState(() => _saving = true);
    try {
      final draft =
          _draft ?? await widget.draftApi.start(widget.schema.serviceId);
      if (draft.schema.version != widget.schema.version ||
          draft.serviceId != widget.schema.serviceId) {
        throw const DraftOrderFailure(
          'تم تحديث النموذج. أعد فتح الخدمة لمتابعة طلبك.',
        );
      }
      final saved = await widget.draftApi.save(
        draft.id,
        Map<String, dynamic>.from(_answers),
      );
      _draft = saved;
      final submitted = await widget.draftApi.submit(saved.id);
      if (!mounted) return;
      // The request has completed: stop the indeterminate progress animation
      // before opening a success dialog that waits for the customer's tap.
      setState(() => _saving = false);
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('تم تقديم طلبك'),
          content: Text(
            'رقم الطلب: ${submitted.id}\nسيتم مراجعة طلبك من الإدارة.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('حسنًا'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is DraftOrderFailure
                ? error.message
                : 'تعذر تقديم الطلب. حاول مرة أخرى.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _validate() {
    final valid = _formKey.currentState?.validate() ?? false;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          valid
              ? 'تمت مراجعة الحقول المطلوبة بنجاح.'
              : 'يرجى استكمال الحقول المطلوبة.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.palladian,
        appBar: AppBar(
          backgroundColor: AppColors.softWhite,
          foregroundColor: AppColors.abyssalBlue,
          title: const Text('نموذج متطلبات الخدمة'),
        ),
        body: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.94, end: 1),
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, child) {
                    return Transform.scale(
                      scale: value,
                      child: Opacity(opacity: value, child: child),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.blueFantastic,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.abyssalBlue.withValues(alpha: 0.10),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.abyssalBlue.withValues(
                              alpha: 0.34,
                            ),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.fact_check_rounded,
                                color: AppColors.champagne,
                                size: 16,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'متطلبات الخدمة',
                                style: TextStyle(
                                  color: AppColors.softWhite,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          widget.schema.title,
                          style: const TextStyle(
                            color: AppColors.softWhite,
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'أكمل المعلومات التالية حتى يصبح طلبك أكثر وضوحًا ودقة.',
                          style: TextStyle(
                            color: AppColors.palladian,
                            height: 1.7,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                for (
                  var index = 0;
                  index < widget.schema.sections.length;
                  index++
                ) ...[
                  _AnimatedSectionCard(
                    order: index + 1,
                    section: widget.schema.sections[index],
                    initialAnswers: _answers,
                    onChanged: _record,
                  ),
                  const SizedBox(height: 14),
                ],
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.softWhite,
                          ),
                        )
                      : const Icon(Icons.bookmark_added_outlined),
                  label: const Text('حفظ المسودة'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.blueFantastic,
                    foregroundColor: AppColors.softWhite,
                    minimumSize: const Size.fromHeight(56),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _saving ? null : _submit,
                  icon: const Icon(Icons.send_rounded),
                  label: const Text('تقديم الطلب'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.truffleTrouble,
                    foregroundColor: AppColors.softWhite,
                    minimumSize: const Size.fromHeight(56),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _validate,
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('مراجعة البيانات'),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AnimatedSectionCard extends StatelessWidget {
  const _AnimatedSectionCard({
    required this.order,
    required this.section,
    required this.initialAnswers,
    required this.onChanged,
  });

  final int order;
  final ServiceFormSection section;
  final Map<String, dynamic> initialAnswers;
  final void Function(String, dynamic) onChanged;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 320 + (order * 60)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, (1 - value) * 18),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.softWhite,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.oatmeal),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.palladian,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$order',
                    style: const TextStyle(
                      color: AppColors.truffleTrouble,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    section.title,
                    style: const TextStyle(
                      color: AppColors.abyssalBlue,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            if (section.description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                section.description,
                style: const TextStyle(
                  color: AppColors.blueFantastic,
                  height: 1.7,
                ),
              ),
            ],
            const SizedBox(height: 18),
            for (final field in section.fields) ...[
              _PreviewField(
                key: ValueKey(field.key),
                field: field,
                initial: initialAnswers[field.key],
                onChanged: (value) => onChanged(field.key, value),
              ),
              const SizedBox(height: 18),
            ],
          ],
        ),
      ),
    );
  }
}

class _PreviewField extends StatefulWidget {
  const _PreviewField({
    super.key,
    required this.field,
    required this.initial,
    required this.onChanged,
  });

  final ServiceFormField field;
  final dynamic initial;
  final ValueChanged<dynamic> onChanged;

  @override
  State<_PreviewField> createState() => _PreviewFieldState();
}

class _PreviewFieldState extends State<_PreviewField> {
  final Set<String> _multiple = {};
  DateTime? _date;

  @override
  void initState() {
    super.initState();
    if (widget.initial is List) {
      _multiple.addAll((widget.initial as List).whereType<String>());
    }
    if (widget.initial is String && widget.initial.isNotEmpty) {
      _date = DateTime.tryParse(widget.initial as String);
    }
  }

  static const Map<String, String> _englishPlatforms = {
    'instagram': 'Instagram',
    'facebook': 'Facebook',
    'tiktok': 'TikTok',
    'snapchat': 'Snapchat',
    'youtube': 'YouTube',
    'linkedin': 'LinkedIn',
    'x': 'X',
    'twitter': 'X',
    'إنستغرام': 'Instagram',
    'فيسبوك': 'Facebook',
    'تيك توك': 'TikTok',
    'سناب شات': 'Snapchat',
    'يوتيوب': 'YouTube',
    'لينكدإن': 'LinkedIn',
    'إكس': 'X',
  };

  String _displayOptionLabel(ServiceFormOption option) {
    return _englishPlatforms[option.value.toLowerCase()] ??
        _englishPlatforms[option.label] ??
        option.label;
  }

  String? _requiredText(String? value) {
    if (widget.field.required && (value == null || value.trim().isEmpty)) {
      return 'هذا الحقل مطلوب';
    }
    if (value != null && value.trim().isNotEmpty) {
      if ((widget.field.type == 'number' || widget.field.type == 'currency') &&
          num.tryParse(value) == null) {
        return 'أدخل رقمًا صحيحًا';
      }
      if (widget.field.type == 'url') {
        final uri = Uri.tryParse(value);
        if (uri == null ||
            !uri.hasAuthority ||
            (uri.scheme != 'https' && uri.scheme != 'http')) {
          return 'أدخل رابطًا يبدأ بـ https:// أو http://';
        }
      }
    }
    return null;
  }

  Future<void> _pickDate(FormFieldState<DateTime> state) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (selected == null || !mounted) {
      return;
    }
    if (widget.field.type == 'datetime') {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
      );
      if (time == null || !mounted) {
        return;
      }
      _date = DateTime(
        selected.year,
        selected.month,
        selected.day,
        time.hour,
        time.minute,
      );
    } else {
      _date = selected;
    }
    setState(() {});
    state.didChange(_date);
    if (_date != null) {
      final iso = _date!.toIso8601String();
      widget.onChanged(
        widget.field.type == 'date' ? iso.substring(0, 10) : iso,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final field = widget.field;
    final label = field.required ? '${field.label} *' : field.label;
    final decoration = InputDecoration(
      labelText: label,
      hintText: field.placeholder.isEmpty ? null : field.placeholder,
      helperText: field.helpText.isEmpty ? null : field.helpText,
      border: const OutlineInputBorder(),
    );

    if (field.type == 'text' ||
        field.type == 'textarea' ||
        field.type == 'number' ||
        field.type == 'currency' ||
        field.type == 'url') {
      return TextFormField(
        initialValue: widget.initial is String
            ? widget.initial as String
            : null,
        onChanged: widget.onChanged,
        textDirection:
            (field.type == 'url' ||
                field.type == 'number' ||
                field.type == 'currency')
            ? TextDirection.ltr
            : TextDirection.rtl,
        textAlign: TextAlign.start,
        enableSuggestions: true,
        autocorrect: true,
        decoration: decoration,
        minLines: field.type == 'textarea' ? 3 : 1,
        maxLines: field.type == 'textarea' ? 6 : 1,
        keyboardType: field.type == 'number' || field.type == 'currency'
            ? const TextInputType.numberWithOptions(decimal: true)
            : field.type == 'url'
            ? TextInputType.url
            : field.type == 'textarea'
            ? TextInputType.multiline
            : TextInputType.text,
        validator: _requiredText,
      );
    }

    if (field.type == 'select' || field.type == 'radio') {
      return DropdownButtonFormField<String>(
        initialValue:
            widget.initial is String && (widget.initial as String).isNotEmpty
            ? widget.initial as String
            : null,
        decoration: decoration,
        items: field.options
            .map(
              (opt) => DropdownMenuItem<String>(
                value: opt.value,
                child: Text(_displayOptionLabel(opt)),
              ),
            )
            .toList(),
        onChanged: widget.onChanged,
        validator: _requiredText,
      );
    }

    if (field.type == 'multi_select') {
      return FormField<Set<String>>(
        initialValue: Set<String>.of(_multiple),
        validator: (value) => field.required && (value == null || value.isEmpty)
            ? 'اختر خيارًا واحدًا على الأقل'
            : null,
        builder: (state) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (field.helpText.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(field.helpText),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in field.options)
                  AnimatedScale(
                    scale: _multiple.contains(option.value) ? 1.04 : 1,
                    duration: const Duration(milliseconds: 170),
                    curve: Curves.easeOutCubic,
                    child: FilterChip(
                      label: Text(_displayOptionLabel(option)),
                      selected: _multiple.contains(option.value),
                      showCheckmark: true,
                      checkmarkColor: AppColors.softWhite,
                      selectedColor: AppColors.blueFantastic,
                      backgroundColor: AppColors.softWhite,
                      labelStyle: TextStyle(
                        color: _multiple.contains(option.value)
                            ? AppColors.softWhite
                            : AppColors.blueFantastic,
                        fontWeight: FontWeight.w800,
                      ),
                      side: BorderSide(
                        color: _multiple.contains(option.value)
                            ? AppColors.blueFantastic
                            : AppColors.oatmeal,
                      ),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            _multiple.add(option.value);
                          } else {
                            _multiple.remove(option.value);
                          }
                        });
                        state.didChange(Set<String>.of(_multiple));
                        widget.onChanged(_multiple.toList(growable: false));
                      },
                    ),
                  ),
              ],
            ),
            if (state.hasError) ...[
              const SizedBox(height: 6),
              Text(
                state.errorText!,
                style: const TextStyle(color: AppColors.truffleTrouble),
              ),
            ],
          ],
        ),
      );
    }

    if (field.type == 'boolean') {
      return FormField<bool>(
        initialValue: widget.initial == true,
        validator: (value) =>
            field.required && value != true ? 'يجب تفعيل هذا الخيار' : null,
        builder: (state) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              title: Text(label),
              subtitle: field.helpText.isEmpty ? null : Text(field.helpText),
              value: state.value ?? false,
              onChanged: (value) {
                state.didChange(value);
                widget.onChanged(value);
              },
              contentPadding: EdgeInsets.zero,
            ),
            if (state.hasError)
              Text(
                state.errorText!,
                style: const TextStyle(color: AppColors.truffleTrouble),
              ),
          ],
        ),
      );
    }

    if (field.type == 'date' || field.type == 'datetime') {
      return FormField<DateTime>(
        initialValue: _date,
        validator: (value) =>
            field.required && value == null ? 'اختر التاريخ' : null,
        builder: (state) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OutlinedButton.icon(
              onPressed: () => _pickDate(state),
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text(
                _date == null
                    ? label
                    : '${_date!.year}-${_date!.month}-${_date!.day}'
                          '${field.type == 'datetime' ? ' ${_date!.hour}:${_date!.minute}' : ''}',
              ),
            ),
            if (state.hasError)
              Text(
                state.errorText!,
                style: const TextStyle(color: AppColors.truffleTrouble),
              ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.palladian,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.abyssalBlue,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
