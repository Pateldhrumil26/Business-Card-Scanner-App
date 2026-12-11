import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import 'package:frontend/features/contacts/models/contact_model.dart';
import 'package:frontend/core/utils/csv_web_downloader_stub.dart'
    if (dart.library.html) 'csv_web_downloader_web.dart';
import 'package:frontend/core/utils/xlsx_export_helper.dart';

class CsvExportHelper {
  static const MethodChannel _downloadChannel = MethodChannel('com.scanx.app/download');

  /// Directly downloads a real Excel (.xlsx) workbook (browser Downloads on Web, MediaStore Downloads + Notification on Android).
  static Future<String> exportContactsToCsv(List<ContactModel> contacts) async {
    final bytes = XlsxExportHelper.buildContactsXlsx(contacts);
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final fileName = 'ScanX_Contacts_$timestamp.xlsx';
    const mimeType = XlsxExportHelper.xlsxMimeType;

    if (kIsWeb) {
      await downloadFileOnWeb(bytes, fileName, mimeType: mimeType);
      return 'Downloaded $fileName';
    }

    if (Platform.isAndroid) {
      try {
        await Permission.notification.request();
      } catch (_) {}

      try {
        final savedName = await _downloadChannel.invokeMethod<String>('saveToDownloads', {
          'bytes': bytes,
          'fileName': fileName,
          'mimeType': mimeType,
        });
        return 'Downloaded ${savedName ?? fileName} to Downloads';
      } catch (e) {
        debugPrint('[CsvExportHelper Native Channel Error]: $e');
      }
    }

    try {
      final downloads = await getDownloadsDirectory();
      if (downloads != null) {
        final file = File('${downloads.path}/$fileName');
        await file.writeAsBytes(bytes, flush: true);
        return 'Saved to ${file.path}';
      }
    } catch (_) {}

    await Share.shareXFiles(
      [XFile.fromData(bytes, name: fileName, mimeType: mimeType)],
      subject: 'ScanX Contacts Export',
    );
    return 'Exported $fileName';
  }
}
