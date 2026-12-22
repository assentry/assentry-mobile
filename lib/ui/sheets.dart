import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import 'widgets.dart';

/// Asks before anything that can't be undone, or is easy to tap by mistake.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
  bool danger = true,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: GT.dark ? const Color(0xFF141414) : GT.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(GT.radius),
      ),
      title: Text(title, style: T.title()),
      content: Text(body, style: T.body(color: GT.ink2)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(c).pop(false),
          child: Text('Cancel', style: T.body(weight: FontWeight.w600)),
        ),
        TextButton(
          onPressed: () {
            Haptics.press();
            Navigator.of(c).pop(true);
          },
          child: Text(
            action,
            style: T.body(
              weight: FontWeight.w700,
              color: danger ? GT.danger : GT.brand,
            ),
          ),
        ),
      ],
    ),
  );
  return ok == true;
}

/// A date from a bottom sheet with a wheel, like the other pickers. Done keeps the date;
/// Clear (only when there is one) sets it back to Not set; dragging it down changes nothing.
/// Returns null when nothing changed, or a record whose date is null when cleared.
Future<({DateTime? date})?> pickDate(
  BuildContext context, {
  required String title,
  DateTime? initial,
}) {
  var chosen = initial ?? DateTime(1990, 1, 1);
  return showModalBottomSheet<({DateTime? date})>(
    context: context,
    useSafeArea: true,
    backgroundColor: GT.dark ? const Color(0xFF111111) : GT.page,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(GT.sheet)),
    ),
    builder: (c) => SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: GT.rule,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 0),
            child: Row(
              children: [
                Expanded(child: Text(title, style: T.heading())),
                if (initial != null)
                  TextButton(
                    onPressed: () => Navigator.of(c).pop((date: null)),
                    child: Text(
                      'Clear',
                      style: T.body(weight: FontWeight.w600, color: GT.ink2),
                    ),
                  ),
                TextButton(
                  onPressed: () {
                    Haptics.select();
                    Navigator.of(c).pop((date: chosen));
                  },
                  child: Text(
                    'Done',
                    style: T.body(weight: FontWeight.w700, color: GT.brand),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 216,
            child: CupertinoTheme(
              data: CupertinoThemeData(
                brightness: GT.dark ? Brightness.dark : Brightness.light,
                textTheme: CupertinoTextThemeData(
                  dateTimePickerTextStyle: T
                      .body(color: GT.ink)
                      .copyWith(fontSize: 21),
                ),
              ),
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.date,
                dateOrder: DatePickerDateOrder.dmy,
                initialDateTime: chosen,
                minimumDate: DateTime(1900),
                maximumDate: DateTime(2100, 12, 31),
                onDateTimeChanged: (d) => chosen = d,
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

/// One choice in a picker.
class PickOption<V> {
  const PickOption(
    this.value,
    this.label, {
    this.leading,
    this.disabledReason,
    this.subtitle,
  });
  final V value;
  final String label;
  final String? subtitle;
  final String? leading;

  /// Shown greyed with this reason, e.g. "Already connected".
  final String? disabledReason;
}

/// Every dropdown on the website is one of these on the phone: a sheet that grows to fit,
/// with search when there are many choices.
Future<V?> pickOne<V>(
  BuildContext context, {
  required String title,
  required List<PickOption<V>> options,
  V? selected,
}) async {
  final result = await _showPicker<V>(
    context,
    title: title,
    options: options,
    selected: {?selected},
    multiple: false,
  );
  return result?.firstOrNull;
}

Future<Set<V>?> pickMany<V>(
  BuildContext context, {
  required String title,
  required List<PickOption<V>> options,
  required Set<V> selected,
}) => _showPicker<V>(
  context,
  title: title,
  options: options,
  selected: selected,
  multiple: true,
);

Future<Set<V>?> _showPicker<V>(
  BuildContext context, {
  required String title,
  required List<PickOption<V>> options,
  required Set<V> selected,
  required bool multiple,
}) {
  return showModalBottomSheet<Set<V>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: GT.dark ? const Color(0xFF111111) : GT.page,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(GT.sheet)),
    ),
    builder: (_) => _Picker<V>(
      title: title,
      options: options,
      selected: selected,
      multiple: multiple,
    ),
  );
}

class _Picker<V> extends StatefulWidget {
  const _Picker({
    required this.title,
    required this.options,
    required this.selected,
    required this.multiple,
  });
  final String title;
  final List<PickOption<V>> options;
  final Set<V> selected;
  final bool multiple;
  @override
  State<_Picker<V>> createState() => _PickerState<V>();
}

class _PickerState<V> extends State<_Picker<V>> {
  late final Set<V> _chosen = {...widget.selected};
  final _search = TextEditingController();
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final shown = widget.options
        .where(
          (o) => _q.isEmpty || o.label.toLowerCase().contains(_q.toLowerCase()),
        )
        .toList();
    final maxHeight = MediaQuery.sizeOf(context).height * 0.75;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: GT.rule,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
              child: Row(
                children: [
                  Expanded(child: Text(widget.title, style: T.heading())),
                  if (widget.multiple)
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(_chosen),
                      child: Text(
                        'Done',
                        style: T.body(weight: FontWeight.w700, color: GT.brand),
                      ),
                    ),
                ],
              ),
            ),
            if (widget.options.length > 8)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Field(
                  controller: _search,
                  hint: 'Search',
                  onChanged: (v) => setState(() => _q = v.trim()),
                ),
              ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 16),
                itemCount: shown.length,
                itemBuilder: (_, i) {
                  final o = shown[i];
                  final on = _chosen.contains(o.value);
                  final disabled = o.disabledReason != null;
                  return Opacity(
                    opacity: disabled ? 0.45 : 1,
                    child: RowTile(
                      title: disabled
                          ? '${o.label} (${o.disabledReason})'
                          : o.label,
                      subtitle: o.subtitle,
                      chevron: false,
                      leading: o.leading == null
                          ? null
                          : Text(
                              o.leading!,
                              style: const TextStyle(fontSize: 22),
                            ),
                      trailing: on
                          ? Icon(Icons.check_rounded, color: GT.brand)
                          : const SizedBox(width: 24),
                      onTap: disabled
                          ? null
                          : () {
                              Haptics.select();
                              if (!widget.multiple) {
                                Navigator.of(context).pop({o.value});
                                return;
                              }
                              setState(
                                () => on
                                    ? _chosen.remove(o.value)
                                    : _chosen.add(o.value),
                              );
                            },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
