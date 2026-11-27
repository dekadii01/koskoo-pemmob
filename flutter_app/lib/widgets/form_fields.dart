import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';
import '../utils/clock.dart';
import '../utils/formatters.dart';
import 'app_icon.dart';
import 'common.dart';
import 'sheet.dart';

/// Label 13 px dengan penanda wajib yang lebih redup.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.required = true, this.size = 13});
  final String text;
  final bool required;
  final double size;
  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(children: [
          TextSpan(text: text, style: T.s(size, weight: T.w500, height: 20)),
          if (required) TextSpan(text: ' *', style: T.s(size, color: AppColors.subtle2, height: 20)),
        ]),
      );
}

InputDecoration fieldDecoration({String? hint, Widget? prefix, Widget? suffix, bool enabled = true}) {
  OutlineInputBorder b(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide(color: c, width: w));
  return InputDecoration(
    hintText: hint,
    hintStyle: T.s(13, color: AppColors.subtle2),
    isDense: true,
    filled: true,
    fillColor: enabled ? Colors.white : AppColors.muted,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    prefixIcon: prefix,
    prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 20),
    suffixIcon: suffix,
    border: b(AppColors.border),
    enabledBorder: b(AppColors.border),
    disabledBorder: b(AppColors.border),
    focusedBorder: b(AppColors.inkStrong, 1.5),
    errorBorder: b(const Color(0xFF555555), 1.5),
    focusedErrorBorder: b(const Color(0xFF555555), 2),
    errorStyle: T.s(12, color: AppColors.ink, height: 20),
    errorMaxLines: 3,
  );
}

/// TextFormField bergaya input Temu Kos (min tinggi 52, radius 17).
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.validator,
    this.keyboardType,
    this.maxLength,
    this.maxLines = 1,
    this.prefixText,
    this.helper,
    this.onChanged,
    this.enabled = true,
    this.obscure = false,
    this.suffix,
    this.required = true,
    this.textInputAction,
    this.inputFormatters,
    this.autofillHints,
    this.helperWidget,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final FormFieldValidator<String>? validator;
  final TextInputType? keyboardType;
  final int? maxLength;
  final int maxLines;
  final String? prefixText;
  final String? helper;
  final Widget? helperWidget;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final bool obscure;
  final Widget? suffix;
  final bool required;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label, required: required),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          validator: validator,
          keyboardType: keyboardType,
          maxLines: obscure ? 1 : maxLines,
          minLines: 1,
          enabled: enabled,
          obscureText: obscure,
          onChanged: onChanged,
          textInputAction: textInputAction ?? (maxLines > 1 ? TextInputAction.newline : TextInputAction.next),
          autofillHints: autofillHints,
          inputFormatters: [
            if (maxLength != null) LengthLimitingTextInputFormatter(maxLength),
            ...?inputFormatters,
          ],
          style: T.s(13.5, height: 24, color: enabled ? AppColors.ink : AppColors.secondary),
          decoration: fieldDecoration(
            hint: hint,
            enabled: enabled,
            suffix: suffix,
            prefix: prefixText == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(left: 16, right: 6),
                    child: Text(prefixText!, style: T.s(13, color: AppColors.inkMuted)),
                  ),
          ),
        ),
        if (helperWidget != null) ...[const SizedBox(height: 8), helperWidget!],
        if (helper != null) ...[
          const SizedBox(height: 8),
          Text(helper!, style: T.s(11, color: AppColors.subtle, height: 20)),
        ],
      ],
    );
  }
}

class SelectOption<V> {
  const SelectOption(this.value, this.label, {this.subtitle});
  final V value;
  final String label;
  final String? subtitle;
}

/// Field pilihan terkontrol yang membuka bottom sheet.
class SelectField<V> extends StatelessWidget {
  const SelectField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.hint = 'Pilih',
    this.validator,
    this.enabled = true,
    this.helper,
    this.required = true,
    this.sheetTitle,
    this.emptyMessage = 'Belum ada pilihan.',
  });

  final String label;
  final V? value;
  final List<SelectOption<V>> options;
  final ValueChanged<V?> onChanged;
  final String hint;
  final String? Function(V?)? validator;
  final bool enabled;
  final String? helper;
  final bool required;
  final String? sheetTitle;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    SelectOption<V>? current;
    for (final o in options) {
      if (o.value == value) current = o;
    }
    return FormField<V>(
      validator: (_) => validator?.call(value),
      builder: (state) {
        final hasError = state.hasError;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FieldLabel(label, required: required),
            const SizedBox(height: 8),
            Semantics(
              button: true,
              enabled: enabled,
              label: '$label: ${current?.label ?? hint}',
              child: InkWell(
                borderRadius: BorderRadius.circular(17),
                onTap: !enabled
                    ? null
                    : () async {
                        final picked = await showAppSheet<SelectOption<V>>(
                          context,
                          title: sheetTitle ?? label,
                          builder: (ctx) => _OptionList<V>(options: options, selected: value, emptyMessage: emptyMessage),
                        );
                        if (picked != null) {
                          onChanged(picked.value);
                          state.didChange(picked.value);
                          if (state.hasError) state.validate();
                        }
                      },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 52),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: enabled ? Colors.white : AppColors.muted,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                      color: hasError ? const Color(0xFF555555) : AppColors.border,
                      width: hasError ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          current?.label ?? hint,
                          style: T.s(13.5,
                              height: 24,
                              color: current == null
                                  ? AppColors.subtle2
                                  : enabled
                                      ? AppColors.ink
                                      : AppColors.secondary),
                        ),
                      ),
                      if (enabled) const AppIcon('chevron', size: 16, color: AppColors.subtle),
                    ],
                  ),
                ),
              ),
            ),
            if (hasError) ...[
              const SizedBox(height: 8),
              Text(state.errorText!, style: T.s(12, height: 20)),
            ],
            if (helper != null) ...[
              const SizedBox(height: 8),
              Text(helper!, style: T.s(11, color: AppColors.subtle, height: 22)),
            ],
          ],
        );
      },
    );
  }
}

class _OptionList<V> extends StatelessWidget {
  const _OptionList({required this.options, required this.selected, required this.emptyMessage});
  final List<SelectOption<V>> options;
  final V? selected;
  final String emptyMessage;
  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(20)),
        child: Text(emptyMessage, style: T.body()),
      );
    }
    return Column(
      children: [
        for (final o in options)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: o.value == selected ? AppColors.inkStrong : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: o.value == selected ? AppColors.inkStrong : const Color(0xFFE9E9E9)),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => Navigator.of(context).pop(o),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(o.label,
                                style: T.s(14,
                                    weight: T.w500, color: o.value == selected ? Colors.white : AppColors.ink, height: 22)),
                            if (o.subtitle != null)
                              Text(o.subtitle!,
                                  style: T.s(11,
                                      color: o.value == selected ? Colors.white70 : AppColors.subtle, height: 18)),
                          ],
                        ),
                      ),
                      if (o.value == selected) const AppIcon('check', size: 16, color: Colors.white),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Field tanggal terkontrol (`YYYY-MM-DD`), default batas atas hari ini.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.validator,
    this.first,
    this.last,
    this.helper,
    this.enabled = true,
  });
  final String label;
  final String? value;
  final ValueChanged<String> onChanged;
  final String? Function(String?)? validator;
  final String? first;
  final String? last;
  final String? helper;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return FormField<String>(
      validator: (_) => validator?.call(value),
      builder: (state) {
        final hasError = state.hasError;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FieldLabel(label),
            const SizedBox(height: 8),
            Semantics(
              button: true,
              label: '$label: ${value == null ? 'belum dipilih' : Fmt.date(value)}',
              child: InkWell(
                borderRadius: BorderRadius.circular(17),
                onTap: !enabled
                    ? null
                    : () async {
                        final lastDate = Clock.parseDate(last ?? Clock.today())!;
                        final firstDate = Clock.parseDate(first ?? '2000-01-01')!;
                        var initial = Clock.parseDate(value) ?? lastDate;
                        if (initial.isAfter(lastDate)) initial = lastDate;
                        if (initial.isBefore(firstDate)) initial = firstDate;
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: initial,
                          firstDate: firstDate,
                          lastDate: lastDate,
                          locale: const Locale('id', 'ID'),
                          helpText: label,
                          cancelText: 'Batal',
                          confirmText: 'Pilih',
                        );
                        if (picked != null) {
                          onChanged(Clock.dateKey(picked));
                          state.didChange(Clock.dateKey(picked));
                          if (state.hasError) state.validate();
                        }
                      },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 52),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: enabled ? Colors.white : AppColors.muted,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                        color: hasError ? const Color(0xFF555555) : AppColors.border, width: hasError ? 1.5 : 1),
                  ),
                  child: Row(children: [
                    Expanded(
                      child: Text(value == null ? 'Pilih tanggal' : Fmt.date(value),
                          style: T.s(13.5, height: 24, color: value == null ? AppColors.subtle2 : AppColors.ink)),
                    ),
                    const AppIcon('chevron', size: 16, color: AppColors.subtle),
                  ]),
                ),
              ),
            ),
            if (hasError) ...[const SizedBox(height: 8), Text(state.errorText!, style: T.s(12, height: 20))],
            if (helper != null) ...[
              const SizedBox(height: 8),
              Text(helper!, style: T.s(11, color: AppColors.subtle, height: 20)),
            ],
          ],
        );
      },
    );
  }
}

/// Membuka pemilih bulan (`YYYY-MM`) dalam bottom sheet.
Future<String?> pickMonth(BuildContext context, String initial, {String title = 'Pilih bulan'}) {
  return showAppSheet<String>(context, title: title, builder: (_) => _MonthPicker(initial: initial));
}

class _MonthPicker extends StatefulWidget {
  const _MonthPicker({required this.initial});
  final String initial;
  @override
  State<_MonthPicker> createState() => _MonthPickerState();
}

class _MonthPickerState extends State<_MonthPicker> {
  late int year = int.tryParse(widget.initial.split('-').first) ?? DateTime.now().year;
  static const _names = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            CircleIconButton(
              icon: 'back',
              size: 44,
              iconSize: 16,
              label: 'Tahun sebelumnya',
              background: Colors.white,
              border: AppColors.border,
              onPressed: year <= 2000 ? null : () => setState(() => year--),
            ),
            Expanded(child: Text('$year', textAlign: TextAlign.center, style: T.s(22, weight: T.w500))),
            CircleIconButton(
              icon: 'arrow',
              size: 44,
              iconSize: 16,
              label: 'Tahun berikutnya',
              background: Colors.white,
              border: AppColors.border,
              onPressed: year >= 2100 ? null : () => setState(() => year++),
            ),
          ],
        ),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.6,
          children: [
            for (var m = 1; m <= 12; m++)
              Builder(builder: (context) {
                final key = '$year-${m.toString().padLeft(2, '0')}';
                final selected = key == widget.initial;
                return Material(
                  color: selected ? AppColors.inkStrong : Colors.white,
                  shape: StadiumBorder(side: BorderSide(color: selected ? AppColors.inkStrong : AppColors.border)),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: () => Navigator.of(context).pop(key),
                    child: Center(
                      child: Text(_names[m - 1],
                          style: T.s(13, weight: T.w500, color: selected ? Colors.white : AppColors.ink)),
                    ),
                  ),
                );
              }),
          ],
        ),
      ],
    );
  }
}

/// Field bulan sewa terkontrol.
class MonthField extends StatelessWidget {
  const MonthField({super.key, required this.label, required this.value, required this.onChanged, this.validator});
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final String? Function(String?)? validator;
  @override
  Widget build(BuildContext context) {
    return FormField<String>(
      validator: (_) => validator?.call(value),
      builder: (state) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FieldLabel(label),
          const SizedBox(height: 8),
          InkWell(
            borderRadius: BorderRadius.circular(17),
            onTap: () async {
              final picked = await pickMonth(context, value, title: label);
              if (picked != null) {
                onChanged(picked);
                state.didChange(picked);
                if (state.hasError) state.validate();
              }
            },
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(17),
                border: Border.all(
                    color: state.hasError ? const Color(0xFF555555) : AppColors.border,
                    width: state.hasError ? 1.5 : 1),
              ),
              child: Row(children: [
                Expanded(child: Text(Fmt.month(value), style: T.s(13.5, height: 24))),
                const AppIcon('chevron', size: 16, color: AppColors.subtle),
              ]),
            ),
          ),
          if (state.hasError) ...[const SizedBox(height: 8), Text(state.errorText!, style: T.s(12, height: 20))],
        ],
      ),
    );
  }
}

/// Pemilih kos bergaya HTML (ikon rumah kiri, permukaan #f5f5f5, radius 20).
class KosPicker extends StatelessWidget {
  const KosPicker({super.key, required this.options, required this.value, required this.onChanged, this.label = 'Kos yang dikelola'});
  final List<SelectOption<int?>> options;
  final int? value;
  final ValueChanged<int?> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    String current = 'Semua kos';
    for (final o in options) {
      if (o.value == value) current = o.label;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: T.s(12, weight: T.w500)),
        const SizedBox(height: 8),
        Semantics(
          button: true,
          label: '$label: $current',
          child: Material(
            color: AppColors.muted,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () async {
                final picked = await showAppSheet<SelectOption<int?>>(
                  context,
                  title: 'Pilih kos',
                  builder: (_) => _OptionList<int?>(options: options, selected: value, emptyMessage: 'Belum ada kos.'),
                );
                if (picked != null) onChanged(picked.value);
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    const AppIcon('house', size: 20, color: AppColors.secondary),
                    const SizedBox(width: 12),
                    Expanded(child: Text(current, style: T.s(13))),
                    const AppIcon('chevron', size: 16, color: AppColors.subtle),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
