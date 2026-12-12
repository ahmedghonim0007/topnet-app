// أكواد المحافظات في التليفون الأرضي المصري (اتصالات).
// الكود هو اللي بيتكتب قبل رقم الأرضي: القاهرة 2، الإسكندرية 3، الدقهلية 50 ... إلخ.

class Governorate {
  final String name;
  final String code;
  const Governorate(this.name, this.code);
}

const List<Governorate> kGovernorates = [
  Governorate('القاهرة', '2'),
  Governorate('الجيزة', '2'),
  Governorate('القليوبية', '13'),
  Governorate('الإسكندرية', '3'),
  Governorate('البحيرة', '45'),
  Governorate('مطروح', '46'),
  Governorate('كفر الشيخ', '47'),
  Governorate('المنوفية', '48'),
  Governorate('الغربية', '40'),
  Governorate('الدقهلية', '50'),
  Governorate('دمياط', '57'),
  Governorate('الشرقية', '55'),
  Governorate('بورسعيد', '66'),
  Governorate('الإسماعيلية', '64'),
  Governorate('السويس', '62'),
  Governorate('شمال سيناء', '68'),
  Governorate('جنوب سيناء', '69'),
  Governorate('الفيوم', '84'),
  Governorate('بني سويف', '82'),
  Governorate('المنيا', '86'),
  Governorate('أسيوط', '88'),
  Governorate('سوهاج', '93'),
  Governorate('قنا', '95'),
  Governorate('الأقصر', '95'),
  Governorate('أسوان', '97'),
  Governorate('البحر الأحمر', '65'),
  Governorate('الوادي الجديد', '92'),
];

Governorate? governorateByCode(String code) {
  for (final g in kGovernorates) {
    if (g.code == code) return g;
  }
  return null;
}

String governorateName(String code) => governorateByCode(code)?.name ?? 'محافظة $code';

/// معرّف البيت: كود المحافظة + الرقم الأرضي، من غير صفر في الأول.
String householdIdFor(String govCode, String landline) {
  var l = landline.replaceAll(RegExp(r'[^0-9]'), '');
  while (l.startsWith('0')) {
    l = l.substring(1);
  }
  return '$govCode-$l';
}

/// التحقق من الرقم الأرضي: من 7 لـ 8 أرقام بعد كود المحافظة.
String? validateLandline(String raw) {
  final l = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (l.isEmpty) return 'اكتب رقم التليفون الأرضي';
  final stripped = l.startsWith('0') ? l.substring(1) : l;
  if (stripped.length < 7) return 'الرقم الأرضي قصير — لازم 7 أو 8 أرقام';
  if (stripped.length > 8) return 'الرقم الأرضي طويل — لازم 7 أو 8 أرقام';
  return null;
}
