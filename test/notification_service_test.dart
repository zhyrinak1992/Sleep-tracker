import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/data/notification_service.dart';

void main() {
  test('retired bedtime reminders are identified for selective cancellation', () {
    for(final id in [1029940000,5000,5001,5059,5099,4200,4213]) {
      expect(NotificationService.isRetiredNightReminderId(id),isTrue,reason:'id $id');
    }
  });
  test('report, audio, trash and unrelated notifications are preserved', () {
    for(final id in [4101,4300,4301,6402612,4199,4214,5060,5100,999999999,1500000000]) {
      expect(NotificationService.isRetiredNightReminderId(id),isFalse,reason:'id $id');
    }
  });
}
