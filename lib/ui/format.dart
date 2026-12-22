import 'package:intl/intl.dart';

/// "21 Dec 2026, 14:03", as the website's `when()`.
String when(DateTime d) => DateFormat.yMMMd().add_jm().format(d);

/// "21 Dec 2026".
String day(DateTime d) => DateFormat.yMMMd().format(d);

/// "just now", "4 min ago", "2 h ago", else the date; as the website's `ago()`.
String ago(DateTime d) {
  final s = DateTime.now().difference(d).inSeconds;
  if (s < 60) return 'just now';
  final m = (s / 60).round();
  if (m < 60) return '$m min ago';
  final h = (m / 60).round();
  if (h < 24) return '$h h ago';
  return day(d);
}

String plural(int n, String one, String many) => n == 1 ? '1 $one' : '$n $many';

String formatSize(int bytes) => bytes < 1024 * 1024
    ? '${(bytes / 1024).round().clamp(1, 1 << 30)} KB'
    : '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';

String shortType(String t) =>
    const {
      'image/jpeg': 'JPEG',
      'image/png': 'PNG',
      'image/webp': 'WebP',
      'application/pdf': 'PDF',
      'application/msword': 'Word',
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document':
          'Word',
      'text/plain': 'text',
    }[t] ??
    t;
