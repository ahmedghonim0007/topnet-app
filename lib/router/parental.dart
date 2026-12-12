// تحكم الوالدين في راوتر ZTE: حظر نت جهاز بجدول أيام وساعات (Ban Internet Access).

import 'package:hasatelnet/router/zte_parse.dart';

class BanRequest {
  final String mac;
  final String label;
  final bool ban;
  final Set<int> days; // 1 = الاثنين ... 7 = الأحد (زي DateTime.weekday)
  final int startMinutes;
  final int endMinutes;

  const BanRequest({
    required this.mac,
    required this.label,
    required this.ban,
    this.days = const {1, 2, 3, 4, 5, 6, 7},
    this.startMinutes = 0,
    this.endMinutes = 1439,
  });

  bool get allDay => startMinutes <= 0 && endMinutes >= 1439;

  String get timeLabel {
    if (allDay) return 'اليوم كله';
    return '${fmtMinutes(startMinutes)} — ${fmtMinutes(endMinutes)}';
  }

  String get daysLabel {
    if (days.length == 7) return 'كل يوم';
    final names = <String>[];
    for (final d in days.toList()..sort()) {
      names.add(dayNames[d] ?? '');
    }
    return names.join('، ');
  }
}

const Map<int, String> dayNames = {
  1: 'الاتنين',
  2: 'التلات',
  3: 'الأربع',
  4: 'الخميس',
  5: 'الجمعة',
  6: 'السبت',
  7: 'الأحد',
};

String fmtMinutes(int minutes) {
  final m = minutes.clamp(0, 1439);
  final h = (m ~/ 60).toString().padLeft(2, '0');
  final mm = (m % 60).toString().padLeft(2, '0');
  return '$h:$mm';
}

/// أسماء بتعرف بيها صفحة تحكم الوالدين من اللينك.
const List<String> kParentalHints = [
  'parental', 'pctl', 'pc_', 'parent_ctrl', 'access_control', 'time_control',
];

bool looksLikeParentalPage(String link) {
  final l = link.toLowerCase();
  return kParentalHints.any(l.contains);
}

/// بيركّب بيانات الفورم من أسماء الحقول اللي بيلاقيها في صفحة الراوتر.
/// أسماء الحقول مش ثابتة من نسخة لنسخة، فبنمشي على الكلمات المفتاحية.
Map<String, String> buildBanBody(HtmlForm form, BanRequest request) {
  final body = <String, String>{};
  for (final field in form.fields) {
    body[field.name] = field.value;
  }
  final days = request.days.isEmpty ? const {1, 2, 3, 4, 5, 6, 7} : request.days;
  var mask = 0;
  for (final d in days) {
    mask |= 1 << (d % 7);
  }
  const weekdayKeys = {
    'sun': 7,
    'mon': 1,
    'tue': 2,
    'wed': 3,
    'thu': 4,
    'fri': 5,
    'sat': 6,
  };

  for (final field in form.fields) {
    final n = field.name.toLowerCase();
    if (n.contains('mac') || n.contains('identity') || n.contains('userid') || n.contains('client')) {
      body[field.name] = request.mac;
    } else if (n.contains('name') || n.contains('desc') || n.contains('comment') || n.contains('title')) {
      body[field.name] = request.label;
    } else if (n.contains('day')) {
      body[field.name] = '$mask';
    } else if (n.contains('start') || n.contains('begin') || n.contains('from')) {
      body[field.name] = fmtMinutes(request.startMinutes);
    } else if (n.contains('end') || n.contains('stop') || n.contains('to') && !n.contains('token')) {
      body[field.name] = fmtMinutes(request.endMinutes);
    } else if (n.contains('action') || n.contains('policy') || n.contains('type')) {
      body[field.name] = '1';
    } else if (n.contains('enable') || n.contains('switch') || n.contains('status') || n.contains('active')) {
      body[field.name] = request.ban ? '1' : '0';
    } else {
      for (final entry in weekdayKeys.entries) {
        if (n.contains(entry.key)) {
          body[field.name] = days.contains(entry.value) ? '1' : '0';
        }
      }
    }
  }
  if (!body.keys.any((k) => k.toLowerCase().contains('add'))) {
    body['Add'] = 'Add';
  }
  return body;
}
