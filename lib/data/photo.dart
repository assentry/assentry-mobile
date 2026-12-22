import 'package:image_picker/image_picker.dart';

import 'api.dart';
import 'auth.dart';

/// The person's photo: shown in the app only, never shared with sites.
abstract final class Photo {
  /// Takes or picks a photo, sized down on the phone, and uploads it. Returns false if they cancelled.
  static Future<bool> change({required bool camera}) async {
    final picked = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
      preferredCameraDevice: CameraDevice.front,
    );
    if (picked == null) return false;
    final bytes = await picked.readAsBytes();
    final type = _typeOf(bytes);
    final start = await Api.instance.post('/me/avatar', {
      'contentType': type,
      'size': bytes.length,
    });
    await Api.instance.upload(
      Map<String, dynamic>.from(start['upload'] as Map),
      bytes,
    );
    final done = await Api.instance.post(
      '/me/avatar/${start['fileId']}/complete',
    );
    Auth.instance.setAvatar(done['avatar'] as String?);
    return true;
  }

  static Future<void> remove() async {
    await Api.instance.del('/me/avatar');
    Auth.instance.setAvatar(null);
  }

  static String _typeOf(List<int> b) {
    if (b.length > 3 && b[0] == 0x89 && b[1] == 0x50) return 'image/png';
    if (b.length > 12 && String.fromCharCodes(b.sublist(8, 12)) == 'WEBP') {
      return 'image/webp';
    }
    return 'image/jpeg';
  }
}
