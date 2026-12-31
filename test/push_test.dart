import 'package:flutter_test/flutter_test.dart';
import 'package:labour_app_android_studio/screens/common/notification_screen.dart';
import 'package:labour_app_android_studio/screens/customer/view_bids_screen.dart';
import 'package:labour_app_android_studio/screens/customer/worker_detail_screen.dart';
import 'package:labour_app_android_studio/screens/worker/worker_job_detail_screen.dart';
import 'package:labour_app_android_studio/services/push_service.dart';

void main() {
  test('Device taps wait for a role and reject malformed alert paths', () {
    PushService.pending = null;
    PushService.open('invalid/path');
    expect(PushService.pending, isNull);
    PushService.open('alert1');
    expect(PushService.pending, 'alert1');
    PushService.pending = null;
  });
  test(
      'Nearby alerts open the job for bidding and accepted offers open assigned work',
      () {
    for (final type in ['nearby', 'accepted']) {
      final page = alertDestination({'type': type, 'jobId': 'job'}, 'worker')
          as WorkerJobDetailScreen;
      expect(page.jobId, 'job');
      expect(page.mine, type == 'accepted');
    }
  });
  test('New bids and reviews open their respective screens', () {
    final page = alertDestination({'type': 'bid', 'jobId': 'job'}, 'customer')
        as ViewBidsScreen;
    expect(page.jobId, 'job');
    expect(alertDestination({'type': 'review'}, 'worker'),
        isA<WorkerDetailScreen>());
    expect(alertDestination({'type': 'bid', 'jobId': 'bad/path'}, 'customer'),
        isNull);
  });
}
