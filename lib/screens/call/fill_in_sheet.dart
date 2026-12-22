import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/countries.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../ui/sheets.dart';
import '../../ui/widgets.dart';
import '../profile/detail_parts.dart';
import '../profile/value_input.dart';

/// Fills in a detail a site asked for, right where the ask is: the right input for its
/// type, then saved to the profile with approval on (the same switch as on Profile).
/// Saving an approved value answers the site's ask. True when it was saved.
Future<bool> fillInDetail(BuildContext context, FieldDescription f) async {
  final Object? value;
  switch (f.type) {
    case 'file':
      if (!await uploadFile(f)) return false;
      await Store.instance.refreshProfile();
      final op = saveOp(
        f,
        Store.instance.profile?.values[f.key],
        edited: false,
        approved: true,
      );
      if (op != null) await op();
      return true;
    case 'date':
      final picked = await pickDate(context, title: f.label);
      final d = picked?.date;
      if (d == null) return false;
      value = DateFormat('yyyy-MM-dd').format(d);
    case 'boolean':
      final picked = await pickOne<bool>(
        context,
        title: f.label,
        options: const [PickOption(true, 'Yes'), PickOption(false, 'No')],
      );
      if (picked == null) return false;
      value = picked;
    case 'country':
    case 'choice':
      final picked = await pickOne<String>(
        context,
        title: f.label,
        options: [
          if (f.type == 'country')
            for (final (code, name) in countries)
              PickOption(code, name, leading: flag(code))
          else
            for (final o in f.options) PickOption(o, o),
        ],
      );
      if (picked == null) return false;
      value = picked;
    default:
      if (!context.mounted) return false;
      final typed = await showModalBottomSheet<Object>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: GT.dark ? const Color(0xFF111111) : GT.page,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(GT.sheet)),
        ),
        builder: (_) => _TypeIt(field: f),
      );
      if (typed == null) return false;
      value = typed;
  }
  final op = saveOp(
    f,
    Store.instance.profile?.values[f.key],
    edited: true,
    value: value,
    approved: true,
  );
  if (op != null) await op();
  return true;
}

/// The sheet for typed details: one box, or an address's parts and country.
class _TypeIt extends StatefulWidget {
  const _TypeIt({required this.field});
  final FieldDescription field;
  @override
  State<_TypeIt> createState() => _TypeItState();
}

class _TypeItState extends State<_TypeIt> {
  late final bool _address = widget.field.type == 'address';
  late final Map<String, TextEditingController> _c = {
    if (_address)
      for (final (k, _) in addressParts) k: TextEditingController()
    else
      'v': TextEditingController(),
  };
  String? _country;
  String? _error;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final Object? v;
    if (_address) {
      final a = <String, dynamic>{
        for (final (k, _) in addressParts)
          if (_c[k]!.text.trim().isNotEmpty) k: _c[k]!.text.trim(),
        'country': ?_country,
      };
      v = a.isEmpty ? null : a;
    } else {
      v = parseTyped(widget.field.type, _c['v']!.text);
    }
    if (v == null) {
      setState(
        () => _error = 'Enter your ${widget.field.label.toLowerCase()}.',
      );
      return;
    }
    Haptics.select();
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.field;
    final long = f.type == 'long_text';
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(GT.margin, 10, GT.margin, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: GT.rule,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(f.label, style: T.heading()),
              const SizedBox(height: 16),
              if (_address) ...[
                for (final (i, (k, label)) in addressParts.indexed) ...[
                  Field(
                    label: label,
                    controller: _c[k]!,
                    autofocus: i == 0,
                    capitalization: TextCapitalization.words,
                    action: TextInputAction.next,
                    error: i == 0 ? _error : null,
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                PickerBox(
                  text: _country == null
                      ? 'Country'
                      : '${flag(_country!)} ${countryName(_country!)}',
                  onTap: () async {
                    final c = await pickOne<String>(
                      context,
                      title: 'Country',
                      selected: _country,
                      options: [
                        for (final (code, name) in countries)
                          PickOption(code, name, leading: flag(code)),
                      ],
                    );
                    if (c != null) setState(() => _country = c);
                  },
                ),
              ] else
                Field(
                  controller: _c['v']!,
                  hint: f.type == 'phone' ? '+44 7700 900123' : null,
                  keyboard: keyboardFor(f.type),
                  maxLines: long ? 4 : 1,
                  autofocus: true,
                  capitalization: f.type == 'text' || long
                      ? TextCapitalization.sentences
                      : TextCapitalization.none,
                  action: long ? TextInputAction.newline : TextInputAction.done,
                  onSubmitted: long ? null : (_) => _save(),
                  error: _error,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                ),
              const SizedBox(height: 20),
              Button(
                'Save and approve',
                icon: Icons.check_rounded,
                expand: true,
                onTap: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
