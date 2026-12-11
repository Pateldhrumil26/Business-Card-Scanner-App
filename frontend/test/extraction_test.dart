import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/utils/local_card_parser.dart';
import 'package:frontend/features/scanner/models/extraction_result_model.dart';

void main() {
  group('CardExtractionResponse (Gemini JSON)', () {
    test('parses multi-person Gemini payload with phones, emails, GST, and confidence', () {
      final json = {
        'success': true,
        'extractionMethod': 'gemini',
        'model': 'gemini-2.5-flash',
        'quotaExceeded': false,
        'contacts': [
          {
            'person_name': 'Dhrumil Patel',
            'designation': 'Software Developer',
            'company_name': 'ABC Technologies',
            'phone_numbers': ['+91 9876543210', '+91 9876543211'],
            'email_addresses': ['dhrumil@example.com', 'info@example.com'],
            'website': 'https://example.com',
            'address': 'Ahmedabad, Gujarat, India',
            'city': 'Ahmedabad',
            'state': 'Gujarat',
            'country': 'India',
            'pincode': '380001',
            'gst_number': '24ABCDE1234F1Z5',
            'services': ['Software Development', 'Mobile Apps'],
            'social_links': ['https://linkedin.com/in/dhrumil'],
            'confidence': {
              'overall': 0.95,
              'person_name': 0.98,
              'company_name': 0.95,
              'phone_numbers': 0.99,
              'email_addresses': 0.99,
            },
          },
          {
            'person_name': 'Ritesh Patel',
            'designation': 'Co-Founder',
            'company_name': 'ABC Technologies',
            'phone_numbers': ['+91 9876500000'],
            'email_addresses': ['ritesh@example.com'],
            'website': 'https://example.com',
            'address': 'Ahmedabad, Gujarat, India',
            'city': 'Ahmedabad',
            'state': 'Gujarat',
            'country': 'India',
            'pincode': null,
            'gst_number': null,
            'services': [],
            'social_links': [],
            'confidence': {
              'overall': 0.91,
              'person_name': 0.92,
              'company_name': 0.95,
              'phone_numbers': 0.9,
              'email_addresses': 0.9,
            },
          },
        ],
        'warnings': [],
      };

      final response = CardExtractionResponse.fromEdgeJson(json);
      expect(response.usedGemini, isTrue);
      expect(response.model, 'gemini-2.5-flash');
      expect(response.contacts.length, 2);
      expect(response.primaryConfidence.overall, 0.95);

      final contact = response.toContactModel();
      expect(contact.personName, 'Dhrumil Patel');
      expect(contact.companyName, 'ABC Technologies');
      expect(contact.phone, '+91 9876543210');
      expect(contact.alternativePhone, '+91 9876543211');
      expect(contact.email, 'dhrumil@example.com');
      expect(contact.gstNumber, '24ABCDE1234F1Z5');
      expect(contact.servicesOffered, 'Software Development, Mobile Apps');
      expect(contact.hasMultiplePersons, isTrue);
      expect(contact.detectedPersons.length, 2);
      expect(contact.notes, contains('info@example.com'));
      expect(contact.notes, contains('linkedin.com/in/dhrumil'));
    });

    test('computes missing fields when Gemini returns nulls', () {
      final response = CardExtractionResponse.fromEdgeJson({
        'success': true,
        'extractionMethod': 'gemini',
        'contacts': [
          {
            'person_name': null,
            'company_name': 'Shri Siddhivinayak Enterprise',
            'phone_numbers': ['6354955982'],
            'email_addresses': [],
            'address': null,
            'services': [],
            'social_links': [],
            'confidence': {'overall': 0.72},
          },
        ],
        'warnings': ['Person name missing'],
      });

      final missing = response.computeMissingFields();
      expect(missing, containsAll(['personName', 'email', 'address']));
      expect(missing, isNot(contains('companyName')));
      expect(missing, isNot(contains('phone')));
    });
  });

  group('LocalCardParser fallback', () {
    test('extracts phone, alt phone, email, GSTIN, and address from raw OCR text', () {
      const ocrText = '''
Shri Siddhivinayak Enterprise
Sunnybhai
M: 6354955982, 9825012345
sales@siddhivinayak.in
www.siddhivinayak.in
GSTIN: 24ABCDE1234F1Z5
Radhika Park Part-1, Gota Road, Ahmedabad 382481
''';
      final parsed = LocalCardParser.parse(ocrText);
      expect(parsed['phone'], '6354955982');
      expect(parsed['alternativePhone'], '9825012345');
      expect(parsed['email'], 'sales@siddhivinayak.in');
      expect(parsed['website'], 'www.siddhivinayak.in');
      expect(parsed['gstNumber'], '24ABCDE1234F1Z5');
      expect(parsed['address'].toString(), contains('Gota Road'));

      final fallback = CardExtractionResponse.fromLocalParser(parsed);
      expect(fallback.usedGemini, isFalse);
      expect(fallback.contacts.length, 1);
      expect(fallback.toContactModel().phone, '6354955982');
    });
  });
}
