import 'package:frontend/features/contacts/models/contact_model.dart';

class VcfHelper {
  /// Generate vCard 3.0 string directly on the client
  static String generateVCard(ContactModel contact) {
    final lines = <String>[
      'BEGIN:VCARD',
      'VERSION:3.0',
    ];

    final fullName = contact.personName.trim().isNotEmpty
        ? contact.personName.trim()
        : 'Unnamed Contact';
    lines.add('FN:${_escape(fullName)}');

    final nameParts = fullName.split(RegExp(r'\s+'));
    final givenName = nameParts.isNotEmpty ? nameParts.first : '';
    final familyName = nameParts.length > 1 ? nameParts.sublist(1).join(' ') : '';
    lines.add('N:${_escape(familyName)};${_escape(givenName)};;;');

    if (contact.companyName.isNotEmpty) {
      lines.add('ORG:${_escape(contact.companyName)}');
    }
    if (contact.designation.isNotEmpty) {
      lines.add('TITLE:${_escape(contact.designation)}');
    }
    if (contact.phone.isNotEmpty) {
      lines.add('TEL;TYPE=CELL,VOICE:${contact.phone}');
    }
    if (contact.alternativePhone.isNotEmpty) {
      lines.add('TEL;TYPE=WORK,VOICE:${contact.alternativePhone}');
    }
    if (contact.email.isNotEmpty) {
      lines.add('EMAIL;TYPE=WORK,INTERNET:${contact.email}');
    }
    if (contact.website.isNotEmpty) {
      lines.add('URL:${contact.website}');
    }
    if (contact.address.isNotEmpty ||
        contact.city.isNotEmpty ||
        contact.state.isNotEmpty ||
        contact.country.isNotEmpty) {
      final street = _escape(contact.address);
      final locality = _escape(contact.city);
      final region = _escape(contact.state);
      final country = _escape(contact.country.isNotEmpty ? contact.country : 'India');
      lines.add('ADR;TYPE=WORK:;;$street;$locality;$region;;$country');
    }

    final noteParts = <String>[];
    if (contact.gstNumber.isNotEmpty) noteParts.add('GST: ${contact.gstNumber}');
    if (contact.category.isNotEmpty) noteParts.add('Category: ${contact.category}');
    if (contact.notes.isNotEmpty) noteParts.add(contact.notes);
    if (noteParts.isNotEmpty) {
      lines.add('NOTE:${_escape(noteParts.join(' | '))}');
    }

    lines.add('REV:${DateTime.now().toUtc().toIso8601String()}');
    lines.add('END:VCARD');

    return lines.join('\r\n');
  }

  static String _escape(String text) {
    if (text.isEmpty) return '';
    return text
        .replaceAll('\\', '\\\\')
        .replaceAll(';', '\\;')
        .replaceAll(',', '\\,')
        .replaceAll('\n', '\\n');
  }
}
