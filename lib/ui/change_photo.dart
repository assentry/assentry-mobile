import 'package:flutter/material.dart';

import '../data/api.dart';
import '../data/auth.dart';
import '../data/photo.dart';
import 'sheets.dart';
import 'toast.dart';

/// Take, choose or remove the profile photo, from one small sheet.
Future<void> changePhoto(BuildContext context) async {
  final has = Auth.instance.person?.avatar != null;
  final choice = await pickOne<String>(
    context,
    title: 'Your photo',
    options: [
      const PickOption('camera', 'Take a photo'),
      const PickOption('library', 'Choose a photo'),
      if (has) const PickOption('remove', 'Remove photo'),
    ],
  );
  if (choice == null) return;
  try {
    if (choice == 'remove') {
      await Photo.remove();
      Toast.show('Photo removed');
    } else if (await Photo.change(camera: choice == 'camera')) {
      Toast.show('Photo updated');
    }
  } on ApiError catch (e) {
    Toast.show(e.message, error: true);
  } catch (_) {
    Toast.show("Couldn't use that photo. Try another.", error: true);
  }
}
