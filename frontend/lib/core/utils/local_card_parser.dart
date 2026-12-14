/// Lightweight on-device fallback parser in case the Supabase Edge Function
/// `extract-card` is not yet deployed or the device is offline.
class LocalCardParser {
  static Map<String, dynamic> parse(String rawText, [List<Map<String, dynamic>>? lineData]) {
    final lines = rawText
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    // Email
    final emailRegex = RegExp(r'[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}');
    final emailMatch = emailRegex.firstMatch(rawText);
    final email = emailMatch?.group(0)?.toLowerCase() ?? '';

    // Website (strip emails first so domains like sales@domain.in don't shadow www.domain.in)
    final textWithoutEmails = rawText.replaceAll(emailRegex, ' ');
    final webMatch = RegExp(r'(?:https?:\/\/)?(?:www\.)?[a-zA-Z0-9\-]+\.[a-zA-Z]{2,}(?:\/\S*)?')
        .allMatches(textWithoutEmails)
        .map((m) => m.group(0) ?? '')
        .firstWhere(
          (w) => w.contains('.'),
          orElse: () => '',
        );

    // Phones
    final phoneMatches = RegExp(r'(?:\+?\d[\d\s\-]{8,14}\d)')
        .allMatches(rawText)
        .map((m) => m.group(0)!.replaceAll(RegExp(r'[\s\-]'), ''))
        .where((p) => p.replaceAll(RegExp(r'\D'), '').length >= 10)
        .toSet()
        .toList();

    final phone = phoneMatches.isNotEmpty ? phoneMatches[0] : '';
    final altPhone = phoneMatches.length > 1 ? phoneMatches[1] : '';

    // GST
    final gstMatch = RegExp(r'\b\d{2}[A-Z]{5}\d{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}\b')
        .firstMatch(rawText.toUpperCase());
    final gstNumber = gstMatch?.group(0) ?? '';

    // Company & Person heuristic using lineData heights if available
    String companyName = '';
    String personName = '';
    final nonContactLines = lines.where((l) {
      final lower = l.toLowerCase();
      return !l.contains('@') &&
          !RegExp(r'\d{6,}').hasMatch(l) &&
          !lower.startsWith('www.') &&
          !lower.startsWith('http');
    }).toList();

    if (lineData != null && lineData.isNotEmpty) {
      final sorted = List<Map<String, dynamic>>.from(lineData)
        ..sort((a, b) => ((b['height'] ?? 0) as num).compareTo((a['height'] ?? 0) as num));
      for (final item in sorted) {
        final t = (item['text'] ?? '').toString().trim();
        if (t.isNotEmpty && nonContactLines.contains(t)) {
          if (companyName.isEmpty) {
            companyName = t;
          } else if (personName.isEmpty && t != companyName) {
            personName = t;
            break;
          }
        }
      }
    }

    if (companyName.isEmpty && nonContactLines.isNotEmpty) {
      companyName = nonContactLines.first;
    }
    if (personName.isEmpty && nonContactLines.length > 1) {
      personName = nonContactLines[1];
    }

    // Address heuristic (lines containing pin code or address keywords)
    final addrLines = lines.where((l) {
      final lower = l.toLowerCase();
      return RegExp(r'\b\d{6}\b').hasMatch(l) ||
          lower.contains('road') ||
          lower.contains('street') ||
          lower.contains('nagar') ||
          lower.contains('floor') ||
          lower.contains('park') ||
          lower.contains('estate');
    }).toList();

    return {
      'personName': personName,
      'companyName': companyName,
      'designation': '',
      'phone': phone,
      'alternativePhone': altPhone,
      'email': email,
      'website': webMatch,
      'address': addrLines.join(', '),
      'city': '',
      'state': '',
      'country': 'India',
      'gstNumber': gstNumber,
      'category': 'Business',
      'servicesOffered': '',
      'missingFields': [
        if (personName.isEmpty) 'personName',
        if (companyName.isEmpty) 'companyName',
        if (phone.isEmpty) 'phone',
      ],
      'hasMultiplePersons': false,
      'detectedPersons': [],
    };
  }
}
