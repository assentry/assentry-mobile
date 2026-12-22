import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../ui/sheets.dart';
import '../../ui/toast.dart';
import '../../ui/widgets.dart';
import 'value_input.dart';

/// "Add a detail", as at the bottom of the website's "Your own data": a bottom sheet over
/// Profile that rises with the keyboard. Dragging it down adds nothing.
class AddDetailSheet extends StatefulWidget {
  const AddDetailSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: GT.dark ? const Color(0xFF111111) : GT.page,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(GT.sheet)),
    ),
    builder: (_) => const AddDetailSheet(),
  );

  @override
  State<AddDetailSheet> createState() => _AddDetailSheetState();
}

class _AddDetailSheetState extends State<AddDetailSheet> {
  final _label = TextEditingController();
  final _options = TextEditingController();
  String _type = 'text';
  bool _busy = false;
  String? _error;

  Future<void> _add() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_label.text.trim().isEmpty) {
      setState(() => _error = 'Give the detail a name.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Api.instance.post('/me/fields', {
        'label': _label.text.trim(),
        'type': _type,
        if (_type == 'choice')
          'options': _options.text
              .split(',')
              .map((o) => o.trim())
              .where((o) => o.isNotEmpty)
              .toList(),
      });
      await Store.instance.refreshProfile();
      if (mounted) Navigator.of(context).pop();
      Toast.show('${_label.text.trim()} added');
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Sits above the keyboard.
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
              Text('Add a detail', style: T.heading()),
              const SizedBox(height: 2),
              Text("For you; sites don't receive it", style: T.secondary()),
              const SizedBox(height: 18),
              Field(
                label: 'Name',
                controller: _label,
                hint: 'e.g. Driving licence category',
                capitalization: TextCapitalization.sentences,
                autofocus: true,
                error: _error,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
              const SizedBox(height: 16),
              Text('Type', style: T.secondary(weight: FontWeight.w600)),
              const SizedBox(height: 6),
              PickerBox(
                text: typeLabels[_type]!,
                onTap: () async {
                  final t = await pickOne<String>(
                    context,
                    title: 'Type',
                    selected: _type,
                    options: [
                      for (final t in fieldTypes) PickOption(t, typeLabels[t]!),
                    ],
                  );
                  if (t != null) setState(() => _type = t);
                },
              ),
              if (_type == 'choice') ...[
                const SizedBox(height: 16),
                Field(
                  label: 'Options (comma-separated)',
                  controller: _options,
                  hint: 'A, B, C1',
                ),
              ],
              const SizedBox(height: 20),
              Button(
                _busy ? 'Adding…' : 'Add',
                icon: Icons.add_rounded,
                expand: true,
                busy: _busy,
                onTap: _add,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
