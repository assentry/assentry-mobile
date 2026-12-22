import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../ui/sheets.dart';
import '../../ui/template/app_page.dart';
import '../../ui/toast.dart';
import '../../ui/widgets.dart';
import 'value_input.dart';

/// "Add a detail", as at the bottom of the website's "Your own data".
class AddDetailScreen extends StatefulWidget {
  const AddDetailScreen({super.key});
  @override
  State<AddDetailScreen> createState() => _AddDetailScreenState();
}

class _AddDetailScreenState extends State<AddDetailScreen> {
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
    return AppPage(
      title: 'Add a detail',
      subtitle: "For you; sites don't receive it",
      showMenu: false,
      bottomBar: Button(
        _busy ? 'Adding…' : 'Add',
        icon: Icons.add_rounded,
        expand: true,
        busy: _busy,
        onTap: _add,
      ),
      slivers: [
        Box(
          Padding(
            padding: const EdgeInsets.fromLTRB(GT.margin, GT.gap, GT.margin, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Field(
                  label: 'Name',
                  controller: _label,
                  hint: 'e.g. Driving licence category',
                  capitalization: TextCapitalization.sentences,
                  autofocus: true,
                ),
                const SizedBox(height: 18),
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
                        for (final t in fieldTypes)
                          PickOption(t, typeLabels[t]!),
                      ],
                    );
                    if (t != null) setState(() => _type = t);
                  },
                ),
                if (_type == 'choice') ...[
                  const SizedBox(height: 18),
                  Field(
                    label: 'Options (comma-separated)',
                    controller: _options,
                    hint: 'A, B, C1',
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: T.secondary(color: GT.danger)),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
