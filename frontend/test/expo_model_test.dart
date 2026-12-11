import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/features/expo_finder/models/expo_model.dart';
import 'package:frontend/features/expo_finder/services/expo_service.dart';

void main() {
  group('Live Expo Timezone Status & Validation', () {
    ExpoModel sampleExpo({
      required DateTime start,
      required DateTime end,
      String timezone = 'Asia/Kolkata',
      ExpoRegistrationStatus visitorReg = ExpoRegistrationStatus.closed,
    }) {
      return ExpoModel(
        id: 'expo-1',
        name: 'Engiexpo Ahmedabad',
        startDate: start,
        endDate: end,
        timezone: timezone,
        city: 'Ahmedabad',
        country: 'India',
        visitorRegistrationStatus: visitorReg,
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
      );
    }

    test('computes Upcoming, Ongoing, and Closed accurately in event timezone', () {
      final expo = sampleExpo(
        start: DateTime.utc(2026, 12, 15),
        end: DateTime.utc(2026, 12, 18),
        timezone: 'Asia/Kolkata', // UTC+05:30
      );

      // 2026-12-14 18:00 UTC => 2026-12-14 23:30 IST (Before start date => Upcoming)
      expect(
        expo.computeLiveStatus(nowUtc: DateTime.utc(2026, 12, 14, 18, 0)),
        ExpoLiveStatus.upcoming,
      );

      // 2026-12-14 19:00 UTC => 2026-12-15 00:30 IST (On start date in IST => Ongoing!)
      expect(
        expo.computeLiveStatus(nowUtc: DateTime.utc(2026, 12, 14, 19, 0)),
        ExpoLiveStatus.ongoing,
      );

      // 2026-12-18 18:00 UTC => 2026-12-18 23:30 IST (Still end date in IST => Ongoing)
      expect(
        expo.computeLiveStatus(nowUtc: DateTime.utc(2026, 12, 18, 18, 0)),
        ExpoLiveStatus.ongoing,
      );

      // 2026-12-18 19:00 UTC => 2026-12-19 00:30 IST (After end date in IST => Closed)
      expect(
        expo.computeLiveStatus(nowUtc: DateTime.utc(2026, 12, 18, 19, 0)),
        ExpoLiveStatus.closed,
      );
    });

    test('keeps registration status independent of event status', () {
      final expo = sampleExpo(
        start: DateTime.utc(2027, 2, 10),
        end: DateTime.utc(2027, 2, 12),
        visitorReg: ExpoRegistrationStatus.closed,
      );

      expect(
        expo.computeLiveStatus(nowUtc: DateTime.utc(2026, 12, 11)),
        ExpoLiveStatus.upcoming,
      );
      expect(expo.visitorRegistrationStatus, ExpoRegistrationStatus.closed);
    });

    test('validates external URLs safely before launching', () {
      expect(ExpoService.isValidExternalUrl('https://elecrama.com'), isTrue);
      expect(ExpoService.isValidExternalUrl('javascript:alert(1)'), isFalse);
      expect(ExpoService.isValidExternalUrl('not-a-url'), isFalse);
      expect(ExpoService.isValidExternalUrl(''), isFalse);
    });
  });
}
