import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'brand.dart';
import 'widgets.dart';

const _navy = Color(0xFF15293D);
const _deepNavy = Color(0xFF0C1827);
const _amber = Color(0xFFF59E0B);

/// The card a waiting ask is shown on, inside the app. It is the lock screen
/// card (ios/AssentryLive/AssentryLive.swift) drawn again, because the app's
/// screens can't use that code: a change to one has to be made to the other.
class AskCard extends StatelessWidget {
  const AskCard({
    super.key,
    required this.from,
    required this.to,
    required this.line,
    required this.headline,
    required this.no,
    required this.yes,
    required this.onNo,
    required this.onYes,
    this.note,
    this.deadline,
    this.busy = false,
  });

  /// The two ends of the row with Assentry between them: "Claude", "oppX".
  final String from;
  final String to;

  /// Who is asking, in full.
  final String line;

  /// What is being asked.
  final String headline;

  /// What Allow would share, when a site asks for details.
  final String? note;

  /// When it can no longer be answered. Null when it doesn't run out.
  final DateTime? deadline;
  final String no;
  final String yes;
  final VoidCallback? onNo;
  final VoidCallback? onYes;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final faint = Colors.white.withValues(alpha: 0.55);
    Widget end(String text) => Flexible(
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: T.secondary(color: Colors.white, weight: FontWeight.w700),
      ),
    );
    return Material(
      type: MaterialType.transparency,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_navy, _deepNavy],
          ),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                end(from),
                const _Chevrons(),
                Wordmark(size: 13, color: Colors.white),
                const _Chevrons(),
                end(to),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              line,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.secondary(color: faint),
            ),
            const SizedBox(height: 6),
            Text(
              headline,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: T.body(color: Colors.white, weight: FontWeight.w700),
            ),
            if (note != null) ...[
              const SizedBox(height: 4),
              Text(note!, maxLines: 2, style: T.secondary(color: faint)),
            ],
            const SizedBox(height: 10),
            _Answerable(
              deadline: deadline,
              builder: (clock) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (clock != null) ...[
                    Text(
                      clock,
                      textAlign: TextAlign.center,
                      style: T
                          .display(color: _amber)
                          .copyWith(
                            fontSize: 24,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                    Text(
                      'minutes remaining',
                      textAlign: TextAlign.center,
                      style: T.secondary(color: faint).copyWith(fontSize: 11),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: _Button(
                          no,
                          color: Colors.white.withValues(alpha: 0.13),
                          ink: Colors.white,
                          onTap: busy ? null : onNo,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _Button(
                          yes,
                          color: _amber,
                          ink: _deepNavy,
                          busy: busy,
                          onTap: busy ? null : onYes,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Counts down to the deadline, and once it has passed says "Expired" where the
/// clock and the answers were.
class _Answerable extends StatefulWidget {
  const _Answerable({required this.deadline, required this.builder});
  final DateTime? deadline;
  final Widget Function(String? clock) builder;
  @override
  State<_Answerable> createState() => _AnswerableState();
}

class _AnswerableState extends State<_Answerable> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    if (widget.deadline != null) {
      _tick = Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.deadline?.difference(DateTime.now());
    if (left == null) return widget.builder(null);
    if (left <= Duration.zero) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(
          'Expired',
          textAlign: TextAlign.center,
          style: T
              .display(color: Colors.white.withValues(alpha: 0.55))
              .copyWith(fontSize: 20),
        ),
      );
    }
    final seconds = (left.inSeconds % 60).toString().padLeft(2, '0');
    return widget.builder('${left.inMinutes}:$seconds');
  }
}

class _Chevrons extends StatelessWidget {
  const _Chevrons();
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final alpha in const [0.3, 0.6, 1.0])
        Align(
          widthFactor: 0.55,
          child: Icon(
            Icons.chevron_right_rounded,
            size: 16,
            color: _amber.withValues(alpha: alpha),
          ),
        ),
    ],
  );
}

class _Button extends StatelessWidget {
  const _Button(
    this.label, {
    required this.color,
    required this.ink,
    required this.onTap,
    this.busy = false,
  });
  final String label;
  final Color color;
  final Color ink;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) => Pressable(
    semantics: label,
    onTap: onTap,
    child: Container(
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(11),
      ),
      child: busy
          ? SizedBox(
              width: 20,
              height: 20,
              child: ALoader(size: 20, color: ink),
            )
          : Text(
              label,
              style: T.body(color: ink, weight: FontWeight.w700),
            ),
    ),
  );
}
