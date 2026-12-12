// قراءة صفحات الراوتر: أجهزة متصلة، لينكات، وفورمات.
// راوتر ZTE ZXHN H188A بيرجّع HTML فيه جداول، وبنقراه من غير ما نعتمد على ترتيب الأعمدة.

import 'package:hasatelnet/models.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

final RegExp kMacRe = RegExp(r'([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}');
final RegExp _ipv4Re = RegExp(r'\b(\d{1,3}\.){3}\d{1,3}\b');
final RegExp _ipv6Re = RegExp(r'\b(?:[0-9A-Fa-f]{0,4}:){2,7}[0-9A-Fa-f]{0,4}\b');

String normalizeMac(String raw) {
  final m = kMacRe.firstMatch(raw);
  final mac = (m?.group(0) ?? raw).toLowerCase().replaceAll('-', ':');
  return mac;
}

String stripTags(String s) =>
    s.replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

/// أسماء الأعمدة اللي بنستخدمها لو الصفحة فيها عناوين واضحة.
class DeviceTableResult {
  final List<RouterDevice> devices;
  final List<String> headers;
  const DeviceTableResult(this.devices, this.headers);
}

DeviceTableResult parseDeviceTable(String html, {Set<String> blockedMacs = const {}}) {
  final doc = html_parser.parse(html);
  final devices = <RouterDevice>[];
  final seen = <String>{};
  final headers = <String>[];

  for (final table in doc.querySelectorAll('table')) {
    for (final th in table.querySelectorAll('th')) {
      final t = th.text.trim();
      if (t.isNotEmpty && !headers.contains(t)) headers.add(t);
    }
  }

  for (final tr in doc.querySelectorAll('tr')) {
    final cells = tr
        .querySelectorAll('td, th')
        .map((e) => e.text.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((t) => t.isNotEmpty)
        .toList();
    if (cells.length < 2) continue;

    String? mac;
    String? ipv4;
    String? ipv6;
    final names = <String>[];
    for (final cell in cells) {
      if (mac == null) {
        final m = kMacRe.firstMatch(cell);
        if (m != null) {
          mac = normalizeMac(m.group(0)!);
          continue;
        }
      }
      if (ipv4 == null && _ipv4Re.hasMatch(cell)) {
        ipv4 = _ipv4Re.firstMatch(cell)!.group(0);
        continue;
      }
      if (ipv6 == null && cell.contains(':') && _ipv6Re.hasMatch(cell) && !cell.contains(' ')) {
        ipv6 = cell;
        continue;
      }
      names.add(cell);
    }
    if (mac == null) continue;
    if (!seen.add(mac)) continue;
    devices.add(RouterDevice(
      name: names.isNotEmpty ? names.first : '',
      mac: mac,
      ipv4: ipv4,
      ipv6: ipv6,
      blocked: blockedMacs.contains(mac),
    ));
  }
  return DeviceTableResult(devices, headers);
}

/// بعض صفحات الراوتر بترجّع JSON فيه الماك والآيبي.
List<RouterDevice> parseDevicesFromJson(Object? data, {Set<String> blockedMacs = const {}}) {
  final out = <RouterDevice>[];
  final seen = <String>{};
  void walk(Object? node) {
    if (node is Map) {
      String? mac;
      String? ip;
      String? name;
      for (final entry in node.entries) {
        final k = entry.key.toString().toLowerCase();
        final v = entry.value;
        if (v is! String) continue;
        if (mac == null && kMacRe.hasMatch(v) && k.contains('mac')) mac = normalizeMac(v);
        if (ip == null && _ipv4Re.hasMatch(v) && (k.contains('ip') || k.contains('addr'))) {
          ip = _ipv4Re.firstMatch(v)!.group(0);
        }
        if (name == null && (k.contains('hostname') || k.contains('name') || k.contains('ssid'))) {
          if (v.trim().isNotEmpty) name = v.trim();
        }
      }
      if (mac != null && seen.add(mac)) {
        out.add(RouterDevice(
          name: name ?? '',
          mac: mac,
          ipv4: ip,
          blocked: blockedMacs.contains(mac),
        ));
      }
      for (final v in node.values) {
        walk(v);
      }
    } else if (node is List) {
      for (final v in node) {
        walk(v);
      }
    }
  }

  walk(data);
  return out;
}

/// كل اللينكات والمسارات اللي في الصفحة، عشان نلاقي صفحات الأجهزة والحظر.
List<String> findLinks(String html) {
  final out = <String>{};
  final doc = html_parser.parse(html);
  for (final el in doc.querySelectorAll('[href], [src], [action]')) {
    for (final attr in const ['href', 'src', 'action']) {
      final v = el.attributes[attr];
      if (v != null && v.trim().isNotEmpty && !v.startsWith('#')) out.add(v.trim());
    }
  }
  for (final m in RegExp(r'''["']([^"']*\.(?:gch|lua)[^"']*)["']''').allMatches(html)) {
    out.add(m.group(1)!);
  }
  for (final m in RegExp(r'''["'](/?getpage[^"']*)["']''').allMatches(html)) {
    out.add(m.group(1)!);
  }
  return out.toList();
}

class FormField {
  final String name;
  final String value;
  const FormField(this.name, this.value);
}

class HtmlForm {
  final String action;
  final String method;
  final List<FormField> fields;
  const HtmlForm(this.action, this.method, this.fields);

  FormField? fieldMatching(RegExp re) {
    for (final f in fields) {
      if (re.hasMatch(f.name)) return f;
    }
    return null;
  }
}

List<HtmlForm> parseForms(String html) {
  final doc = html_parser.parse(html);
  final forms = <HtmlForm>[];
  for (final form in doc.querySelectorAll('form')) {
    final fields = <FormField>[];
    for (final input in form.querySelectorAll('input')) {
      final name = input.attributes['name'];
      if (name == null || name.isEmpty) continue;
      final type = (input.attributes['type'] ?? 'text').toLowerCase();
      if (type == 'submit' || type == 'button') continue;
      if (type == 'checkbox' || type == 'radio') {
        if (!input.attributes.containsKey('checked')) continue;
        fields.add(FormField(name, input.attributes['value'] ?? 'on'));
        continue;
      }
      fields.add(FormField(name, input.attributes['value'] ?? ''));
    }
    for (final sel in form.querySelectorAll('select')) {
      final name = sel.attributes['name'];
      if (name == null) continue;
      final selected = sel.querySelectorAll('option').where((o) => o.attributes.containsKey('selected')).toList();
      final value = selected.isNotEmpty
          ? (selected.first.attributes['value'] ?? selected.first.text.trim())
          : (sel.querySelectorAll('option').isNotEmpty
              ? (sel.querySelectorAll('option').first.attributes['value'] ?? '')
              : '');
      fields.add(FormField(name, value));
    }
    forms.add(HtmlForm(
      form.attributes['action'] ?? '',
      (form.attributes['method'] ?? 'get').toLowerCase(),
      fields,
    ));
  }
  return forms;
}

/// أسماء الماك اللي ظاهرة في صفحة القائمة السودا.
Set<String> parseMacList(String html) {
  final out = <String>{};
  for (final m in kMacRe.allMatches(html)) {
    out.add(normalizeMac(m.group(0)!));
  }
  return out;
}

/// كلمات بنعرف بيها صفحة الأجهزة أو صفحة الحظر من اللينك.
const List<String> kDevicePageHints = [
  'station', 'client', 'device', 'host', 'lanstatus', 'wlanstatus', 'assoc',
];

const List<String> kBlockPageHints = [
  'access', 'black', 'filter', 'firewall', 'acl', 'macfilter', 'deny',
];

bool looksLikeDevicePage(String link) {
  final l = link.toLowerCase();
  return kDevicePageHints.any(l.contains);
}

bool looksLikeBlockPage(String link) {
  final l = link.toLowerCase();
  return kBlockPageHints.any(l.contains);
}

dom.Document parseDoc(String html) => html_parser.parse(html);

/// فورم الدخول في صفحة الراوتر (لو الصفحة بتطلب تسجيل دخول).
HtmlForm? findLoginForm(String html) {
  // لو الصفحة فيها زرار خروج يبقى احنا داخلين بالفعل، والفورم اللي فيها مش فورم دخول.
  final lower = html.toLowerCase();
  if (lower.contains('logout') || lower.contains('log_out') || lower.contains('signout')) {
    return null;
  }
  final forms = parseForms(html);
  for (final f in forms) {
    if (f.fields.any((x) => x.name.toLowerCase().contains('pass'))) return f;
  }
  final doc = parseDoc(html);
  final pwd = doc.querySelector('input[type=password]');
  if (pwd == null) return null;
  final fields = <FormField>[];
  for (final input in doc.querySelectorAll('input')) {
    final name = input.attributes['name'];
    if (name == null || name.isEmpty) continue;
    final type = (input.attributes['type'] ?? 'text').toLowerCase();
    if (type == 'submit' || type == 'button') continue;
    if ((type == 'checkbox' || type == 'radio') && !input.attributes.containsKey('checked')) {
      continue;
    }
    fields.add(FormField(name, input.attributes['value'] ?? ''));
  }
  return HtmlForm('', 'post', fields);
}

/// أسماء الصفحات الداخلية في نسخ ZTE الحديثة (بتتجاب بـ ?_type=menuData&_tag=...).
List<String> extractMenuTags(String text) {
  final out = <String>{};
  for (final m in RegExp(r'[A-Za-z0-9_]+(?:_lua)?\.lua').allMatches(text)) {
    out.add(m.group(0)!);
  }
  for (final m in RegExp(r'_tag=([A-Za-z0-9_.]+)').allMatches(text)) {
    out.add(m.group(1)!);
  }
  return out.toList();
}

/// أول جزء من الرد، عشان يتشال في تقرير التشخيص.
String snippet(String body, [int max = 140]) {
  final clean = body.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (clean.length <= max) return clean;
  return '${clean.substring(0, max)}…';
}
