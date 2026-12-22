import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/api.dart';
import '../data/auth.dart';

/// The person's photo, or their initials when they have none.
class PersonAvatar extends StatefulWidget {
  const PersonAvatar({super.key, this.size = 40, this.onBand = true});
  final double size;

  /// Drawn on the header band (white-on-tint initials) or on a card.
  final bool onBand;

  @override
  State<PersonAvatar> createState() => _PersonAvatarState();
}

class _PersonAvatarState extends State<PersonAvatar> {
  static final Map<String, Uint8List> _cache = {};
  String? _loading;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Auth.instance,
      builder: (context, _) {
        final person = Auth.instance.person;
        final avatar = person?.avatar;
        final bytes = avatar == null ? null : _cache[avatar];
        if (avatar != null && bytes == null && _loading != avatar) {
          _loading = avatar;
          Api.instance
              .bytes('/me/avatar')
              .then((b) {
                _cache[avatar] = b;
                if (mounted) setState(() {});
              })
              .catchError((_) {});
        }
        final s = widget.size;
        return Container(
          width: s,
          height: s,
          alignment: Alignment.center,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.onBand
                ? GT.bandInk.withValues(alpha: 0.14)
                : GT.brandTint,
          ),
          child: bytes != null
              ? Image.memory(
                  bytes,
                  width: s,
                  height: s,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                )
              : Text(
                  person?.initials ?? '',
                  style: T
                      .body(
                        weight: FontWeight.w700,
                        color: widget.onBand ? GT.bandInk : GT.brand,
                      )
                      .copyWith(fontSize: s * 0.36, height: 1),
                ),
        );
      },
    );
  }
}
