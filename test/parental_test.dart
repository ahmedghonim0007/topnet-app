import 'package:flutter_test/flutter_test.dart';
import 'package:hasatelnet/router/parental.dart';
import 'package:hasatelnet/router/zte_parse.dart';

void main() {
  test('بيجهز بيانات حظر بجدول من أسماء حقول الراوتر', () {
    const page = '''
    <form action="/cgi-bin/parental" method="post">
      <input type="hidden" name="csrf" value="55">
      <input name="UserName" value="">
      <input name="MacAddress" value="">
      <input name="DayMask" value="">
      <input name="StartTime" value="">
      <input name="EndTime" value="">
      <input name="Action" value="">
      <input name="Enable" value="">
    </form>''';
    final form = parseForms(page).first;
    final body = buildBanBody(
      form,
      const BanRequest(
        mac: 'AA:3B:85:60:D8:56',
        label: 'realme-CST',
        ban: true,
        days: {6, 7},
        startMinutes: 600,
        endMinutes: 1320,
      ),
    );
    expect(body['csrf'], '55');
    expect(body['MacAddress'], 'AA:3B:85:60:D8:56');
    expect(body['UserName'], 'realme-CST');
    expect(body['StartTime'], '10:00');
    expect(body['EndTime'], '22:00');
    expect(body['Enable'], '1');
    // السبت (6) والأحد (7) بس: 6%7=6 → 1<<6، 7%7=0 → 1<<0
    expect(body['DayMask'], '${1 << 6 | 1 << 0}');
  });

  test('أسماء الأيام والساعات بالعربي', () {
    const req = BanRequest(mac: 'aa:3b:85:60:d8:56', label: 'x', ban: true);
    expect(req.daysLabel, 'كل يوم');
    expect(req.timeLabel, 'اليوم كله');
    const night = BanRequest(
      mac: 'aa:3b:85:60:d8:56',
      label: 'x',
      ban: true,
      days: {5},
      startMinutes: 0,
      endMinutes: 360,
    );
    expect(night.daysLabel, 'الجمعة');
    expect(night.timeLabel, '00:00 — 06:00');
  });
}
