import 'package:flutter_test/flutter_test.dart';
import 'package:hasatelnet/lan/lan_sync.dart';

void main() {
  test('جهاز الأدمن بيستقبل تقرير الاستهلاك ويرد بإعدادات البيت', () async {
    final host = LanHost();
    Map<String, dynamic>? received;
    await host.start(
      householdId: '2-23456789',
      snapshot: () => {
        'planTotalBytes': 200,
        'renewalDay': 5,
        'quotas': {'a1': 50},
      },
      onReport: (report) => received = report,
    );

    final res = await LanClient.pushReport(
      host: '127.0.0.1',
      householdId: '2-23456789',
      accountId: 'a1',
      name: 'أحمد',
      usedBytes: 12345,
    );

    expect(res, isNotNull);
    expect(res!['planTotalBytes'], 200);
    expect((res!['quotas'] as Map)['a1'], 50);
    expect(received, isNotNull);
    expect(received!['accountId'], 'a1');
    expect(received!['usedBytes'], 12345);

    await host.stop();
  });
}
