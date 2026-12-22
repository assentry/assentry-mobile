import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

import '../../core/theme.dart';
import '../../data/countries.dart';
import '../../data/models.dart';
import '../../ui/sheets.dart';
import '../../ui/widgets.dart';

/// True when a value counts as not filled in, as the website's `isEmpty`.
bool isEmptyValue(Object? v) {
  if (v == null || v == '') return true;
  if (v is Map) return v.values.every((x) => x == null || x == '');
  return false;
}

/// A value as one line of text, for a row.
String describeValue(FieldDescription f, Object? v) {
  if (isEmptyValue(v)) return 'Not set';
  switch (f.type) {
    case 'boolean':
      return v == true ? 'Yes' : 'No';
    case 'country':
      return '${flag('$v')} ${countryName('$v')}';
    case 'phone':
      try {
        return PhoneNumber.parse('$v').format();
      } catch (_) {
        return '$v';
      }
    case 'date':
      final d = DateTime.tryParse('$v');
      return d == null ? '$v' : DateFormat.yMMMd().format(d);
    case 'address':
      final a = Map<String, dynamic>.from(v as Map);
      final parts = [
        a['street_address'],
        a['locality'],
        a['region'],
        a['postal_code'],
        if (a['country'] != null) countryName('${a['country']}'),
      ].where((x) => x != null && '$x'.isNotEmpty).join(', ');
      return parts.isNotEmpty ? parts : '${a['formatted'] ?? 'Not set'}';
    case 'file':
      return '${(v as Map)['filename'] ?? 'File'}';
    default:
      return '$v';
  }
}

/// The right input for a detail's type, as the website's ValueInput.
class ValueInput extends StatelessWidget {
  const ValueInput({
    super.key,
    required this.field,
    required this.value,
    required this.onChanged,
    this.autofocus = false,
  });
  final FieldDescription field;
  final Object? value;
  final ValueChanged<Object?> onChanged;

  /// Puts the cursor in the field (keyboard up) as soon as it shows.
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final text = value == null ? '' : '$value';
    switch (field.type) {
      case 'phone':
        return PhoneInput(value: text, onChanged: onChanged);
      case 'boolean':
        return Segmented<String>(
          options: const [
            ('', 'Not set', null),
            ('yes', 'Yes', null),
            ('no', 'No', null),
          ],
          value: value == true ? 'yes' : (value == false ? 'no' : ''),
          onChanged: (v) => onChanged(v == '' ? null : v == 'yes'),
        );
      case 'choice':
        return PickerBox(
          text: text.isEmpty ? 'Choose…' : text,
          placeholder: text.isEmpty,
          onTap: () async {
            final picked = await pickOne<String>(
              context,
              title: field.label,
              selected: text,
              options: [
                const PickOption('', 'Not set'),
                for (final o in field.options) PickOption(o, o),
              ],
            );
            if (picked != null) onChanged(picked.isEmpty ? null : picked);
          },
        );
      case 'country':
        return CountryBox(
          value: text,
          onChanged: onChanged,
          title: field.label,
        );
      case 'date':
        final d = DateTime.tryParse(text);
        return PickerBox(
          text: d == null ? 'Choose a date' : DateFormat.yMMMMd().format(d),
          placeholder: d == null,
          icon: Icons.calendar_today_rounded,
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: d ?? DateTime(1990),
              firstDate: DateTime(1900),
              lastDate: DateTime(2100),
            );
            if (picked != null) {
              onChanged(DateFormat('yyyy-MM-dd').format(picked));
            }
          },
          onClear: d == null ? null : () => onChanged(null),
        );
      case 'address':
        return AddressInput(
          value: value is Map
              ? Map<String, dynamic>.from(value as Map)
              : const {},
          onChanged: onChanged,
        );
      default:
        return _TextValue(
          field: field,
          value: text,
          onChanged: onChanged,
          autofocus: autofocus,
        );
    }
  }
}

class _TextValue extends StatefulWidget {
  const _TextValue({
    required this.field,
    required this.value,
    required this.onChanged,
    this.autofocus = false,
  });
  final bool autofocus;
  final FieldDescription field;
  final String value;
  final ValueChanged<Object?> onChanged;
  @override
  State<_TextValue> createState() => _TextValueState();
}

class _TextValueState extends State<_TextValue> {
  late final _c = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(_TextValue old) {
    super.didUpdateWidget(old);
    // Reload when the value changes from outside (saved, discarded, deleted).
    if (widget.value != _c.text && _parsed(_c.text) != _parsed(widget.value)) {
      _c.text = widget.value;
    }
  }

  Object? _parsed(String v) {
    final t = widget.field.type;
    if (v.trim().isEmpty) return null;
    if (t == 'integer') return int.tryParse(v.trim()) ?? v;
    if (t == 'decimal') return num.tryParse(v.trim()) ?? v;
    return v;
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.field.type;
    return Field(
      controller: _c,
      autofocus: widget.autofocus,
      maxLines: t == 'long_text' ? 6 : 1,
      hint: const {'url': 'https://', 'email': 'you@example.com'}[t],
      keyboard: switch (t) {
        'email' => TextInputType.emailAddress,
        'url' => TextInputType.url,
        'integer' => const TextInputType.numberWithOptions(signed: true),
        'decimal' => const TextInputType.numberWithOptions(
          signed: true,
          decimal: true,
        ),
        'long_text' => TextInputType.multiline,
        _ => TextInputType.text,
      },
      capitalization: t == 'text' || t == 'long_text'
          ? TextCapitalization.sentences
          : TextCapitalization.none,
      formatters: t == 'integer'
          ? [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*'))]
          : null,
      onChanged: (v) => widget.onChanged(_parsed(v)),
    );
  }
}

/// A box that opens a picker.
class PickerBox extends StatelessWidget {
  const PickerBox({
    super.key,
    required this.text,
    required this.onTap,
    this.placeholder = false,
    this.leading,
    this.icon,
    this.onClear,
  });
  final String text;
  final VoidCallback onTap;
  final bool placeholder;
  final String? leading;
  final IconData? icon;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Pressable(
    semantics: text,
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 50),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: GT.dark ? const Color(0x0DFFFFFF) : GT.card,
        borderRadius: BorderRadius.circular(GT.control),
        border: Border.all(color: GT.cardBorder),
      ),
      child: Row(
        children: [
          if (leading != null) ...[
            Text(leading!, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              text,
              style: T.body(color: placeholder ? GT.ink3 : GT.ink),
            ),
          ),
          if (onClear != null)
            IconButton(
              tooltip: 'Clear',
              onPressed: onClear,
              icon: Icon(Icons.close_rounded, size: 18, color: GT.ink3),
            ),
          Icon(
            icon ?? Icons.expand_more_rounded,
            size: icon == null ? 22 : 18,
            color: GT.ink3,
          ),
        ],
      ),
    ),
  );
}

class CountryBox extends StatelessWidget {
  const CountryBox({
    super.key,
    required this.value,
    required this.onChanged,
    required this.title,
    this.hint = 'Choose a country…',
  });
  final String value;
  final ValueChanged<String?> onChanged;
  final String title;
  final String hint;
  @override
  Widget build(BuildContext context) => PickerBox(
    text: value.isEmpty ? hint : countryName(value),
    leading: value.isEmpty ? null : flag(value),
    placeholder: value.isEmpty,
    onTap: () async {
      final picked = await pickOne<String>(
        context,
        title: title,
        selected: value,
        options: [
          const PickOption('', 'Not set'),
          for (final (code, name) in countries)
            PickOption(code, name, leading: flag(code)),
        ],
      );
      if (picked != null) onChanged(picked.isEmpty ? null : picked);
    },
  );
}

/// Street, town, region, postcode, country, as the website.
class AddressInput extends StatefulWidget {
  const AddressInput({super.key, required this.value, required this.onChanged});
  final Map<String, dynamic> value;
  final ValueChanged<Object?> onChanged;
  @override
  State<AddressInput> createState() => _AddressInputState();
}

class _AddressInputState extends State<AddressInput> {
  static const _parts = [
    ('street_address', 'Street and number'),
    ('locality', 'Town or city'),
    ('region', 'County, state or region'),
    ('postal_code', 'Postcode'),
  ];
  late final _c = {
    for (final (k, _) in _parts)
      k: TextEditingController(text: '${widget.value[k] ?? ''}'),
  };

  @override
  void didUpdateWidget(AddressInput old) {
    super.didUpdateWidget(old);
    for (final (k, _) in _parts) {
      final v = '${widget.value[k] ?? ''}';
      if (_c[k]!.text != v) _c[k]!.text = v;
    }
  }

  void _set(String k, String? v) {
    final next = Map<String, dynamic>.from(widget.value)
      ..remove('formatted')
      ..[k] = (v == null || v.isEmpty) ? null : v;
    next.removeWhere((_, x) => x == null);
    widget.onChanged(next.isEmpty ? null : next);
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (a['formatted'] != null &&
            a['street_address'] == null &&
            a['locality'] == null) ...[
          Text(
            'Previously saved as: ${a['formatted']}. Fill in the parts below to update it.',
            style: T.secondary(),
          ),
          const SizedBox(height: 10),
        ],
        for (final (k, label) in _parts) ...[
          Field(
            controller: _c[k]!,
            hint: label,
            capitalization: TextCapitalization.words,
            onChanged: (v) => _set(k, v),
          ),
          const SizedBox(height: 10),
        ],
        CountryBox(
          value: '${a['country'] ?? ''}',
          title: 'Country',
          hint: 'Country…',
          onChanged: (v) => _set('country', v),
        ),
      ],
    );
  }
}

/// A phone number as a country (flag and dialling code) plus the number. The value is always the
/// full international number, e.g. +447700900123, as on the website.
class PhoneInput extends StatefulWidget {
  const PhoneInput({super.key, required this.value, required this.onChanged});
  final String value;
  final ValueChanged<Object?> onChanged;
  @override
  State<PhoneInput> createState() => _PhoneInputState();
}

class _PhoneInputState extends State<PhoneInput> {
  late IsoCode _country;
  final _local = TextEditingController();
  String _lastSent = '';

  static IsoCode _home() {
    final region = ui.PlatformDispatcher.instance.locale.countryCode;
    return IsoCode.values.where((c) => c.name == region).firstOrNull ??
        IsoCode.GB;
  }

  static String dial(IsoCode c) => PhoneNumber(isoCode: c, nsn: '').countryCode;

  void _load(String value) {
    _lastSent = value;
    PhoneNumber? p;
    try {
      if (value.isNotEmpty) p = PhoneNumber.parse(value);
    } catch (_) {}
    _country = p?.isoCode ?? _home();
    final national = p == null
        ? value.replaceFirst(RegExp(r'^\+\d+\s*'), '')
        : p.format(format: PhoneNumberFormat.national);
    _local.text = national;
  }

  @override
  void initState() {
    super.initState();
    _load(widget.value);
  }

  @override
  void didUpdateWidget(PhoneInput old) {
    super.didUpdateWidget(old);
    if (widget.value != _lastSent) setState(() => _load(widget.value));
  }

  void _send() {
    final digits = _local.text.replaceAll(RegExp(r'[^\d]'), '');
    String? full;
    if (digits.isNotEmpty) {
      try {
        full = PhoneNumber.parse(
          _local.text,
          destinationCountry: _country,
        ).international;
      } catch (_) {
        full = '+${dial(_country)}$digits';
      }
    }
    _lastSent = full ?? '';
    widget.onChanged(full);
  }

  @override
  Widget build(BuildContext context) {
    final countryCodes = countries
        .where((c) => IsoCode.values.any((i) => i.name == c.$1))
        .toList();
    return Row(
      children: [
        Pressable(
          semantics: 'Country code',
          onTap: () async {
            final picked = await pickOne<String>(
              context,
              title: 'Country code',
              selected: _country.name,
              options: [
                for (final (code, name) in countryCodes)
                  PickOption(
                    code,
                    '$name +${dial(IsoCode.values.byName(code))}',
                    leading: flag(code),
                  ),
              ],
            );
            if (picked == null) return;
            setState(() => _country = IsoCode.values.byName(picked));
            _send();
          },
          child: Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: GT.dark ? const Color(0x0DFFFFFF) : GT.card,
              borderRadius: BorderRadius.circular(GT.control),
              border: Border.all(color: GT.cardBorder),
            ),
            child: Row(
              children: [
                Text(flag(_country.name), style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 6),
                Text('+${dial(_country)}', style: T.body()),
                Icon(Icons.expand_more_rounded, size: 18, color: GT.ink3),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Field(
            controller: _local,
            hint: 'Phone number',
            keyboard: TextInputType.phone,
            autofill: const [AutofillHints.telephoneNumberNational],
            onChanged: (_) => _send(),
          ),
        ),
      ],
    );
  }
}
