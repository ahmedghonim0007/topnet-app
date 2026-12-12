import 'package:flutter_test/flutter_test.dart';
import 'package:hasatelnet/router/zte_parse.dart';

const String devicePage = '''
<html><body>
<table class="tab">
  <tr><th>Name</th><th>MAC Address</th><th>IPv4 Address</th><th>IPv6 Address</th></tr>
  <tr><td>realme-CST</td><td>aa:3b:85:60:d8:56</td><td>192.168.1.8</td><td>fe80::a83b:85ff:fe60:d856</td></tr>
  <tr><td>ghonim</td><td>02:26:04:5B:10:43</td><td>192.168.1.6</td><td>fe80::2:26ff:fe04:5b10</td></tr>
</table>
<a href="/getpage.gch?pid=1002&nextpage=net_wlan_access_t.gch">Access Control</a>
<a href="/getpage.gch?pid=1002&nextpage=net_wlanstation_status_t.gch">WLAN Devices</a>
</body></html>
''';

void main() {
  test('بيقرا جدول أجهزة الراوتر بالاسم والماك والآيبي', () {
    final result = parseDeviceTable(devicePage);
    expect(result.devices.length, 2);
    expect(result.devices.first.name, 'realme-CST');
    expect(result.devices.first.mac, 'aa:3b:85:60:d8:56');
    expect(result.devices.first.ipv4, '192.168.1.8');
    expect(result.devices.first.ipv6, 'fe80::a83b:85ff:fe60:d856');
    expect(result.devices[1].mac, '02:26:04:5b:10:43');
    expect(result.headers, contains('MAC Address'));
  });

  test('بيعرف الأجهزة المحظورة', () {
    final result = parseDeviceTable(devicePage, blockedMacs: {'aa:3b:85:60:d8:56'});
    expect(result.devices.first.blocked, isTrue);
    expect(result.devices[1].blocked, isFalse);
  });

  test('بيلاقي صفحات الأجهزة والحظر من اللينكات', () {
    final links = findLinks(devicePage);
    expect(links.any(looksLikeDevicePage), isTrue);
    expect(links.any(looksLikeBlockPage), isTrue);
  });

  test('بيقرا فورم الحظر بالماك', () {
    const formPage = '''
    <form action="/cgi-bin/luci/access" method="post">
      <input type="hidden" name="token" value="77">
      <input name="MACAddress" value="">
      <input type="checkbox" name="Enable" checked value="1">
      <input type="submit" name="Add" value="Add">
    </form>''';
    final forms = parseForms(formPage);
    expect(forms.length, 1);
    expect(forms.first.action, '/cgi-bin/luci/access');
    final macField = forms.first.fieldMatching(RegExp('mac', caseSensitive: false));
    expect(macField?.name, 'MACAddress');
    expect(forms.first.fields.any((f) => f.name == 'Enable'), isTrue);
  });

  test('بيقرا الأجهزة من JSON لو الصفحة بترجّع JSON', () {
    final devices = parseDevicesFromJson({
      'clients': [
        {'hostname': 'realme-CST', 'MACAddress': 'aa:3b:85:60:d8:56', 'IPAddress': '192.168.1.8'},
        {'hostname': 'ghonim', 'MACAddress': '02:26:04:5b:10:43', 'IPAddress': '192.168.1.6'},
      ]
    });
    expect(devices.length, 2);
    expect(devices.first.name, 'realme-CST');
  });
}
