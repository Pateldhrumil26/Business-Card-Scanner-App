import 'dart:typed_data';

Future<void> downloadFileOnWeb(
  Uint8List bytes,
  String fileName, {
  String mimeType = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
}) async {
  // No-op on non-web platforms
}
