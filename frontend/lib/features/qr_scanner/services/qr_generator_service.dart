import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

class QrGeneratorService {
  static String buildVCardPayload({
    required String fullName,
    String company = '',
    String designation = '',
    String phone = '',
    String email = '',
    String website = '',
    String address = '',
  }) {
    final buf = StringBuffer()
      ..writeln('BEGIN:VCARD')
      ..writeln('VERSION:3.0')
      ..writeln('FN:${fullName.trim()}');
    if (company.trim().isNotEmpty) buf.writeln('ORG:${company.trim()}');
    if (designation.trim().isNotEmpty) buf.writeln('TITLE:${designation.trim()}');
    if (phone.trim().isNotEmpty) buf.writeln('TEL:${phone.trim()}');
    if (email.trim().isNotEmpty) buf.writeln('EMAIL:${email.trim()}');
    if (website.trim().isNotEmpty) buf.writeln('URL:${website.trim()}');
    if (address.trim().isNotEmpty) buf.writeln('ADR:;;${address.trim()};;;;');
    buf.write('END:VCARD');
    return buf.toString();
  }

  static String buildWifiPayload({
    required String ssid,
    required String password,
    required String securityType,
  }) {
    final sec = securityType.toUpperCase();
    return 'WIFI:T:$sec;S:${ssid.trim()};P:${password.trim()};;';
  }

  static String buildEventPayload({
    required String eventName,
    String attendeeName = '',
    String organization = '',
    String eventDate = '',
    String ticketId = '',
  }) {
    final buf = StringBuffer()
      ..writeln('BEGIN:VEVENT')
      ..writeln('SUMMARY:${eventName.trim()}');
    if (eventDate.trim().isNotEmpty) buf.writeln('DTSTART:${eventDate.trim()}');
    if (organization.trim().isNotEmpty) buf.writeln('LOCATION:${organization.trim()}');
    final descParts = [
      if (attendeeName.trim().isNotEmpty) 'Attendee: ${attendeeName.trim()}',
      if (ticketId.trim().isNotEmpty) 'Ticket ID: ${ticketId.trim()}',
    ];
    if (descParts.isNotEmpty) buf.writeln('DESCRIPTION:${descParts.join(' | ')}');
    buf.write('END:VEVENT');
    return buf.toString();
  }

  static String buildUpiPayload({
    required String upiId,
    required String merchantName,
    String amount = '',
  }) {
    final params = <String, String>{
      'pa': upiId.trim(),
      'pn': merchantName.trim(),
      'cu': 'INR',
      if (amount.trim().isNotEmpty) 'am': amount.trim(),
    };
    return Uri(scheme: 'upi', host: 'pay', queryParameters: params).toString();
  }

  static Future<Uint8List> renderQrToPngBytes({
    required String data,
    Color foreground = const Color(0xFF0F172A),
    Color background = Colors.white,
    double size = 1024,
  }) async {
    final painter = QrPainter(
      data: data,
      version: QrVersions.auto,
      errorCorrectionLevel: QrErrorCorrectLevel.H,
      gapless: true,
      eyeStyle: QrEyeStyle(
        eyeShape: QrEyeShape.square,
        color: foreground,
      ),
      dataModuleStyle: QrDataModuleStyle(
        dataModuleShape: QrDataModuleShape.square,
        color: foreground,
      ),
    );

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final bgPaint = Paint()..color = background;
    canvas.drawRect(Rect.fromLTWH(0, 0, size, size), bgPaint);

    const padding = 64.0;
    canvas.save();
    canvas.translate(padding, padding);
    painter.paint(canvas, Size(size - padding * 2, size - padding * 2));
    canvas.restore();

    final picture = recorder.endRecording();
    final image = await picture.toImage(size.toInt(), size.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw Exception('Failed to render QR image.');
    }
    return byteData.buffer.asUint8List();
  }
}
