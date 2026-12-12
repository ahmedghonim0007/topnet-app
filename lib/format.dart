// تنسيق الأرقام والوحدات بالعربي المصري.

const int kGb = 1024 * 1024 * 1024;
const int kMb = 1024 * 1024;

/// بيلف أي أرقام أو ماك أو آيبي بعوازل اتجاه، عشان ما تتقلبش جوه واجهة عربية.
String ltr(String s) => '\u2066$s\u2069';

const List<String> kMonthNames = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

String fmtBytes(int bytes) {
  final b = bytes < 0 ? 0 : bytes;
  // أرقام صحيحة من غير فاصلة: الفاصلة العشرية بتتقري بالعكس في الواجهة العربية.
  if (b >= 1024 * kGb) return '${ltr((b / (1024 * kGb)).toStringAsFixed(1))} تيرا';
  if (b >= kGb) {
    final v = b / kGb;
    if (v < 1.5) return '${ltr((b / kMb).round().toString())} ميجا';
    return '${ltr(v.round().toString())} جيجا';
  }
  if (b >= kMb) return '${ltr((b / kMb).round().toString())} ميجا';
  if (b >= 1024) return '${ltr((b / 1024).round().toString())} كيلو';
  return '${ltr('$b')} بايت';
}

String fmtGb(int bytes) {
  final v = bytes / kGb;
  if (v == v.roundToDouble()) return ltr(v.toStringAsFixed(0));
  if (v < 1.5) return ltr((v * 1024).round().toString());
  return ltr(v.round().toString());
}

String fmtSpeed(num mbps) {
  if (mbps <= 0) return '—';
  return '${ltr(mbps.round().toString())} ميجا/ث';
}

String fmtDate(DateTime d) => ltr('${d.day}/${d.month}/${d.year}');

String fmtShortDate(DateTime d) => '${d.day} ${kMonthNames[d.month - 1]}';

String fmtPct(num ratio) {
  final v = (ratio * 100);
  if (v.isNaN || v.isInfinite) return '0%';
  return ltr('${v.clamp(0, 999).round()}%');
}

String fmtCountdown(DateTime target, DateTime now) {
  final diff = target.difference(now);
  if (diff.isNegative) return 'النهاردة';
  final days = diff.inDays;
  if (days >= 2) return 'باقي $days يوم';
  if (days == 1) return 'باقي يوم';
  final hours = diff.inHours;
  if (hours >= 1) return 'باقي $hours ساعة';
  return 'باقي ${diff.inMinutes} دقيقة';
}
