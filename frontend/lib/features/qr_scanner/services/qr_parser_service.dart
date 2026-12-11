import 'package:frontend/features/qr_scanner/models/qr_extraction_model.dart';

class QrParserService {
  /// Attempts instant local parsing. Returns null if content is unknown/complex
  /// and should be escalated to Gemini AI (`extract-qr`).
  static QrExtractionModel? parseLocally(
    String rawValue, {
    String barcodeFormat = 'QR_CODE',
  }) {
    final trimmed = rawValue.trim();
    if (trimmed.isEmpty) {
      return const QrExtractionModel(
        category: 'text',
        title: 'Empty Code',
        subtitle: 'No content detected',
      );
    }

    final upper = trimmed.toUpperCase();

    // 1. vCard
    if (upper.contains('BEGIN:VCARD')) {
      return _parseVCard(trimmed);
    }

    // 2. Wi-Fi QR
    if (upper.startsWith('WIFI:')) {
      return _parseWifi(trimmed);
    }

    // 3. UPI Payment QR
    if (trimmed.toLowerCase().startsWith('upi://pay')) {
      return _parseUpi(trimmed);
    }

    // 4. Calendar / Event QR (iCalendar VEVENT)
    if (upper.contains('BEGIN:VEVENT')) {
      return _parseVEvent(trimmed);
    }

    // 5. Website URL
    final uri = Uri.tryParse(trimmed);
    if (uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty) {
      return QrExtractionModel(
        category: 'url',
        title: uri.host,
        subtitle: 'Website URL',
        fields: [
          QrFieldItem(label: 'Host', value: uri.host),
          QrFieldItem(label: 'Full URL', value: trimmed),
        ],
      );
    }

    // 6. 1D Product / Retail Barcodes
    final fmtUpper = barcodeFormat.toUpperCase();
    const productFormats = {
      'EAN_8',
      'EAN_13',
      'UPC_A',
      'UPC_E',
      'CODE_128',
      'CODE_39',
      'CODE_93',
      'CODABAR',
      'ITF',
    };
    if (productFormats.contains(fmtUpper)) {
      return QrExtractionModel(
        category: 'product',
        title: trimmed,
        subtitle: 'Barcode ($fmtUpper)',
        fields: [
          QrFieldItem(label: 'Barcode Value', value: trimmed),
          QrFieldItem(label: 'Format', value: fmtUpper),
        ],
      );
    }

    // Short plain text (<= 120 chars, single line, no key:value structure)
    if (!trimmed.contains('\n') &&
        trimmed.length <= 120 &&
        !trimmed.contains(':')) {
      return QrExtractionModel(
        category: 'text',
        title: trimmed,
        subtitle: 'Plain Text',
        fields: [QrFieldItem(label: 'Text', value: trimmed)],
      );
    }

    // Unknown/complex multi-line or structured text -> escalate to Gemini
    return null;
  }

  static QrExtractionModel _parseVCard(String raw) {
    final lines = raw.replaceAll('\r\n', '\n').split('\n');
    String fullName = '';
    String company = '';
    String title = '';
    String phone = '';
    String email = '';
    String website = '';
    String address = '';

    for (final line in lines) {
      final idx = line.indexOf(':');
      if (idx <= 0) continue;
      final key = line.substring(0, idx).toUpperCase();
      final val = line.substring(idx + 1).trim();
      if (val.isEmpty) continue;

      if (key == 'FN' || key.startsWith('FN;')) {
        fullName = val;
      } else if (key == 'N' || key.startsWith('N;')) {
        if (fullName.isEmpty) {
          fullName = val.split(';').where((s) => s.trim().isNotEmpty).join(' ');
        }
      } else if (key == 'ORG' || key.startsWith('ORG;')) {
        company = val.replaceAll(';', ' ').trim();
      } else if (key == 'TITLE' || key.startsWith('TITLE;')) {
        title = val;
      } else if (key == 'TEL' || key.startsWith('TEL;')) {
        if (phone.isEmpty) phone = val;
      } else if (key == 'EMAIL' || key.startsWith('EMAIL;')) {
        if (email.isEmpty) email = val;
      } else if (key == 'URL' || key.startsWith('URL;')) {
        if (website.isEmpty) website = val;
      } else if (key == 'ADR' || key.startsWith('ADR;')) {
        if (address.isEmpty) {
          address = val
              .split(';')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .join(', ');
        }
      }
    }

    final fields = <QrFieldItem>[
      if (fullName.isNotEmpty) QrFieldItem(label: 'Full Name', value: fullName),
      if (company.isNotEmpty) QrFieldItem(label: 'Company', value: company),
      if (title.isNotEmpty) QrFieldItem(label: 'Designation', value: title),
      if (phone.isNotEmpty) QrFieldItem(label: 'Phone', value: phone),
      if (email.isNotEmpty) QrFieldItem(label: 'Email', value: email),
      if (website.isNotEmpty) QrFieldItem(label: 'Website', value: website),
      if (address.isNotEmpty) QrFieldItem(label: 'Address', value: address),
    ];

    return QrExtractionModel(
      category: 'contact',
      title: fullName.isNotEmpty
          ? fullName
          : (company.isNotEmpty ? company : 'Contact QR'),
      subtitle: [title, company].where((e) => e.isNotEmpty).join(' • '),
      fields: fields,
      contactMapping: QrContactMapping(
        fullName: fullName,
        company: company,
        jobTitle: title,
        phone: phone,
        email: email,
        website: website,
        address: address,
      ),
    );
  }

  static QrExtractionModel _parseWifi(String raw) {
    final body = raw.substring(5); // after WIFI:
    String ssid = '';
    String security = 'WPA';
    String password = '';

    for (final part in body.split(';')) {
      if (part.startsWith('S:') || part.startsWith('s:')) {
        ssid = part.substring(2);
      } else if (part.startsWith('T:') || part.startsWith('t:')) {
        security = part.substring(2).toUpperCase();
      } else if (part.startsWith('P:') || part.startsWith('p:')) {
        password = part.substring(2);
      }
    }

    return QrExtractionModel(
      category: 'wifi',
      title: ssid.isNotEmpty ? ssid : 'Wi-Fi Network',
      subtitle: 'Security: ${security.isEmpty ? 'Open' : security}',
      fields: [
        if (ssid.isNotEmpty) QrFieldItem(label: 'Network Name (SSID)', value: ssid),
        QrFieldItem(
          label: 'Security Type',
          value: security.isEmpty ? 'None' : security,
        ),
        if (password.isNotEmpty) QrFieldItem(label: 'Password', value: password),
      ],
    );
  }

  static QrExtractionModel _parseUpi(String raw) {
    final uri = Uri.tryParse(raw);
    final params = uri?.queryParameters ?? {};
    final pa = params['pa'] ?? '';
    final pn = params['pn'] ?? '';
    final am = params['am'] ?? '';
    final cu = params['cu'] ?? 'INR';
    final tr = params['tr'] ?? '';

    return QrExtractionModel(
      category: 'payment_upi',
      title: pn.isNotEmpty ? pn : (pa.isNotEmpty ? pa : 'UPI Payment'),
      subtitle: pa.isNotEmpty ? 'UPI: $pa' : 'UPI Payment QR',
      fields: [
        if (pn.isNotEmpty) QrFieldItem(label: 'Merchant Name', value: pn),
        if (pa.isNotEmpty) QrFieldItem(label: 'UPI ID', value: pa),
        if (am.isNotEmpty) QrFieldItem(label: 'Amount', value: am),
        if (cu.isNotEmpty) QrFieldItem(label: 'Currency', value: cu),
        if (tr.isNotEmpty) QrFieldItem(label: 'Transaction Ref', value: tr),
      ],
    );
  }

  static QrExtractionModel _parseVEvent(String raw) {
    final lines = raw.replaceAll('\r\n', '\n').split('\n');
    String summary = '';
    String location = '';
    String start = '';
    String description = '';

    for (final line in lines) {
      final idx = line.indexOf(':');
      if (idx <= 0) continue;
      final key = line.substring(0, idx).toUpperCase();
      final val = line.substring(idx + 1).trim();
      if (key.startsWith('SUMMARY')) summary = val;
      if (key.startsWith('LOCATION')) location = val;
      if (key.startsWith('DTSTART')) start = val;
      if (key.startsWith('DESCRIPTION')) description = val;
    }

    return QrExtractionModel(
      category: 'event_badge',
      title: summary.isNotEmpty ? summary : 'Event QR',
      subtitle: location.isNotEmpty ? location : 'Event Details',
      fields: [
        if (summary.isNotEmpty) QrFieldItem(label: 'Event', value: summary),
        if (start.isNotEmpty) QrFieldItem(label: 'Date / Time', value: start),
        if (location.isNotEmpty) QrFieldItem(label: 'Location', value: location),
        if (description.isNotEmpty) QrFieldItem(label: 'Details', value: description),
      ],
    );
  }
}
