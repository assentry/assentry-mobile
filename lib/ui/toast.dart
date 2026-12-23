import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/action_log.dart';
import '../data/settings.dart';

/// Short messages ("Saved", "Agent deleted") at the TOP of the screen, under the status bar.
/// One at a time: a new message replaces the one showing. Tap or swipe up to dismiss.
abstract final class Toast {
  static OverlayEntry? _entry;
  static Timer? _timer;
  static final overlayKey = GlobalKey<OverlayState>();

  /// A success message is also kept on the Notifications page, as something the
  /// person did; `log: false` for ones that change nothing of theirs (a theme, a hint).
  static void show(
    String message, {
    String? action,
    VoidCallback? onAction,
    bool error = false,
    bool log = true,
  }) {
    if (!error && log) ActionLog.instance.add(message);
    hide();
    final overlay = overlayKey.currentState;
    if (overlay == null) return;
    _entry = OverlayEntry(
      builder: (_) => _ToastView(
        message: message,
        action: action,
        error: error,
        onAction: () {
          hide();
          onAction?.call();
        },
        onClose: hide,
      ),
    );
    overlay.insert(_entry!);
    _timer = Timer(Duration(seconds: action == null ? 3 : 5), hide);
  }

  static void hide() {
    _timer?.cancel();
    _timer = null;
    _entry?.remove();
    _entry = null;
  }
}

class _ToastView extends StatefulWidget {
  const _ToastView({
    required this.message,
    this.action,
    required this.error,
    required this.onAction,
    required this.onClose,
  });
  final String message;
  final String? action;
  final bool error;
  final VoidCallback onAction;
  final VoidCallback onClose;
  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView>
    with SingleTickerProviderStateMixin {
  late final _in = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: Settings.instance.reduceMotion ? 0 : 220),
  )..forward();

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bg = GT.dark ? const Color(0xFF1A1A1A) : GT.brand;
    return Positioned(
      top: top + 8,
      left: 16,
      right: 16,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, -1.3),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: _in, curve: Curves.easeOutCubic)),
        child: Material(
          color: Colors.transparent,
          child: Semantics(
            liveRegion: true,
            child: GestureDetector(
              onTap: widget.onClose,
              onVerticalDragEnd: (_) => widget.onClose(),
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  16,
                  12,
                  widget.action == null ? 16 : 6,
                  12,
                ),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(GT.control),
                  border: GT.dark
                      ? Border.all(color: const Color(0x26FFFFFF))
                      : null,
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 18,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    if (widget.error) ...[
                      const Icon(
                        Icons.error_outline_rounded,
                        color: Color(0xFFFCA5A5),
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Text(
                        widget.message,
                        style: T.body(
                          color: Colors.white,
                          weight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (widget.action != null)
                      TextButton(
                        onPressed: widget.onAction,
                        child: Text(
                          widget.action!,
                          style: T.body(
                            color: Colors.white,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
