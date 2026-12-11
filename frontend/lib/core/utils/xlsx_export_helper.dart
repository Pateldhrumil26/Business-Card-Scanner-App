import 'dart:convert';
import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:frontend/features/contacts/models/contact_model.dart';

/// Pure-Dart minimal `.xlsx` (OOXML) generator with zero external dependencies.
/// Produces a real Excel workbook readable by Microsoft Excel, Google Sheets, WPS, and LibreOffice.
class XlsxExportHelper {
  static const String xlsxMimeType =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  static String _xmlEscape(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;')
        // Strip control chars invalid in XML 1.0
        .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), ' ');
  }

  static String _colLetter(int indexZeroBased) {
    var n = indexZeroBased + 1;
    final sb = StringBuffer();
    while (n > 0) {
      final rem = (n - 1) % 26;
      sb.writeCharCode(65 + rem);
      n = (n - 1) ~/ 26;
    }
    return sb.toString().split('').reversed.join();
  }

  static Uint8List buildContactsXlsx(List<ContactModel> contacts) {
    const headers = [
      'Sr No',
      'Person Name',
      'Company Name',
      'Designation',
      'Phone',
      'Alternative Phone',
      'Email',
      'Website',
      'Address',
      'City',
      'State',
      'Country',
      'GST Number',
      'Services',
      'Notes',
      'Created At',
    ];

    final dateFmt = DateFormat('dd MMM yyyy, hh:mm a');
    final rows = <List<String>>[headers];

    for (int i = 0; i < contacts.length; i++) {
      final c = contacts[i];
      rows.add([
        '${i + 1}',
        c.personName,
        c.companyName,
        c.designation,
        c.phone,
        c.alternativePhone,
        c.email,
        c.website,
        c.address,
        c.city,
        c.state,
        c.country,
        c.gstNumber,
        c.servicesOffered,
        c.notes,
        c.createdAt != null ? dateFmt.format(c.createdAt!.toLocal()) : '',
      ]);
    }

    final sheetXml = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write(
          '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">')
      ..write('<sheetData>');

    for (int r = 0; r < rows.length; r++) {
      final rowNum = r + 1;
      sheetXml.write('<row r="$rowNum">');
      final cols = rows[r];
      for (int c = 0; c < cols.length; c++) {
        final ref = '${_colLetter(c)}$rowNum';
        final val = _xmlEscape(cols[c].trim());
        final styleAttr = r == 0 ? ' s="1"' : '';
        sheetXml.write(
          '<c r="$ref"$styleAttr t="inlineStr"><is><t>$val</t></is></c>',
        );
      }
      sheetXml.write('</row>');
    }
    sheetXml.write('</sheetData></worksheet>');

    const contentTypesXml =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
        '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
        '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
        '</Types>';

    const rootRelsXml =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
        '</Relationships>';

    const workbookXml =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        '<sheets><sheet name="Contacts" sheetId="1" r:id="rId1"/></sheets>'
        '</workbook>';

    const workbookRelsXml =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
        '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
        '</Relationships>';

    const stylesXml =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        '<fonts count="2">'
        '<font><sz val="11"/><name val="Calibri"/></font>'
        '<font><b/><sz val="11"/><name val="Calibri"/></font>'
        '</fonts>'
        '<fills count="2">'
        '<fill><patternFill patternType="none"/></fill>'
        '<fill><patternFill patternType="gray125"/></fill>'
        '</fills>'
        '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
        '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
        '<cellXfs count="2">'
        '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
        '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
        '</cellXfs>'
        '</styleSheet>';

    return _buildZip({
      '[Content_Types].xml': utf8.encode(contentTypesXml),
      '_rels/.rels': utf8.encode(rootRelsXml),
      'xl/workbook.xml': utf8.encode(workbookXml),
      'xl/_rels/workbook.xml.rels': utf8.encode(workbookRelsXml),
      'xl/styles.xml': utf8.encode(stylesXml),
      'xl/worksheets/sheet1.xml': utf8.encode(sheetXml.toString()),
    });
  }

  static Uint8List _buildZip(Map<String, List<int>> entries) {
    final out = BytesBuilder();
    final centralDir = BytesBuilder();
    int offset = 0;

    for (final entry in entries.entries) {
      final nameBytes = utf8.encode(entry.key);
      final data = Uint8List.fromList(entry.value);
      final crc = _crc32(data);

      final localHeader = ByteData(30);
      localHeader.setUint32(0, 0x04034b50, Endian.little);
      localHeader.setUint16(4, 20, Endian.little); // version needed
      localHeader.setUint16(6, 0x0800, Endian.little); // UTF-8 flag
      localHeader.setUint16(8, 0, Endian.little); // compression = store
      localHeader.setUint16(10, 0, Endian.little); // mod time
      localHeader.setUint16(12, 0, Endian.little); // mod date
      localHeader.setUint32(14, crc, Endian.little);
      localHeader.setUint32(18, data.length, Endian.little);
      localHeader.setUint32(22, data.length, Endian.little);
      localHeader.setUint16(26, nameBytes.length, Endian.little);
      localHeader.setUint16(28, 0, Endian.little);

      out.add(localHeader.buffer.asUint8List());
      out.add(nameBytes);
      out.add(data);

      final cdHeader = ByteData(46);
      cdHeader.setUint32(0, 0x02014b50, Endian.little);
      cdHeader.setUint16(4, 20, Endian.little);
      cdHeader.setUint16(6, 20, Endian.little);
      cdHeader.setUint16(8, 0x0800, Endian.little);
      cdHeader.setUint16(10, 0, Endian.little);
      cdHeader.setUint16(12, 0, Endian.little);
      cdHeader.setUint16(14, 0, Endian.little);
      cdHeader.setUint32(16, crc, Endian.little);
      cdHeader.setUint32(20, data.length, Endian.little);
      cdHeader.setUint32(24, data.length, Endian.little);
      cdHeader.setUint16(28, nameBytes.length, Endian.little);
      cdHeader.setUint16(30, 0, Endian.little);
      cdHeader.setUint16(32, 0, Endian.little);
      cdHeader.setUint16(34, 0, Endian.little);
      cdHeader.setUint16(36, 0, Endian.little);
      cdHeader.setUint32(38, 0, Endian.little);
      cdHeader.setUint32(42, offset, Endian.little);

      centralDir.add(cdHeader.buffer.asUint8List());
      centralDir.add(nameBytes);

      offset += 30 + nameBytes.length + data.length;
    }

    final cdBytes = centralDir.toBytes();
    final eocd = ByteData(22);
    eocd.setUint32(0, 0x06054b50, Endian.little);
    eocd.setUint16(4, 0, Endian.little);
    eocd.setUint16(6, 0, Endian.little);
    eocd.setUint16(8, entries.length, Endian.little);
    eocd.setUint16(10, entries.length, Endian.little);
    eocd.setUint32(12, cdBytes.length, Endian.little);
    eocd.setUint32(16, offset, Endian.little);
    eocd.setUint16(20, 0, Endian.little);

    out.add(cdBytes);
    out.add(eocd.buffer.asUint8List());
    return out.toBytes();
  }

  static int _crc32(Uint8List bytes) {
    int crc = 0xFFFFFFFF;
    for (final b in bytes) {
      crc ^= b;
      for (int i = 0; i < 8; i++) {
        crc = (crc & 1) != 0 ? (crc >>> 1) ^ 0xEDB88320 : (crc >>> 1);
      }
    }
    return crc ^ 0xFFFFFFFF;
  }
}
