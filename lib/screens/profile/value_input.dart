import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

import '../../core/theme.dart';
import '../../data/countries.dart';
import '../../data/models.dart';
import '../../ui/widgets.dart';

/// The parts of an address, in the order they are typed.
const addressParts = [
  ('street_address', 'Street and number'),
  ('locality', 'Town or city'),
  ('region', 'County, state or region'),
  ('postal_code', 'Postcode'),
];

/// What was typed, as the value to save for a detail of this type: phone numbers in
/// international form (the phone's own country when there is no +), numbers as numbers.
Object? parseTyped(String type, String typed) {
  final s = typed.trim();
  if (s.isEmpty) return null;
  switch (type) {
    case 'integer':
      return int.tryParse(s) ?? s;
    case 'decimal':
      return num.tryParse(s) ?? s;
    case 'phone':
      // Kept as typed when it can't be read as a real number.
      return parsePhone(s, homeCountry()) ?? s;
    default:
      return s;
  }
}

/// The phone's own country (its region setting), for a phone number's country code.
String homeCountry() {
  final region = ui.PlatformDispatcher.instance.locale.countryCode;
  return IsoCode.values.any((c) => c.name == region) ? region! : 'GB';
}

/// A country's calling code, like "44", or null when there isn't one.
String? dialCode(String country) {
  final iso = IsoCode.values.where((c) => c.name == country).firstOrNull;
  return iso == null ? null : PhoneNumber(isoCode: iso, nsn: '').countryCode;
}

/// A phone number typed after a chosen country's code, in international form, or null
/// when it isn't a real number for that country. A number typed with its own + wins.
String? parsePhone(String typed, String country) {
  final s = typed.trim();
  if (s.isEmpty) return null;
  String? real(String n) {
    try {
      final p = PhoneNumber.parse(n);
      return p.isValid() ? p.international : null;
    } catch (_) {
      return null;
    }
  }

  if (s.startsWith('+')) return real(s);
  final code = dialCode(country);
  if (code == null) return null;
  final digits = s.replaceAll(RegExp(r'[^0-9]'), '');
  // As people write it at home (07911 ...) or without the 0 (7911 ...).
  return real('+$code$digits') ??
      (digits.startsWith('0') ? real('+$code${digits.substring(1)}') : null);
}

/// The keyboard for typing a detail of this type.
TextInputType keyboardFor(String type) => switch (type) {
  'email' => TextInputType.emailAddress,
  'url' => TextInputType.url,
  'phone' => TextInputType.phone,
  'integer' => const TextInputType.numberWithOptions(signed: true),
  'decimal' => const TextInputType.numberWithOptions(
    signed: true,
    decimal: true,
  ),
  'long_text' => TextInputType.multiline,
  _ => TextInputType.text,
};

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
