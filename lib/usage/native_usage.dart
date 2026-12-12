// قراءة استهلاك النت من أندرويد نفسه (UsageStats / NetworkStatsManager).
// الراوتر مافيهوش عدّاد لكل جهاز، فكل موبايل بيقيس نفسه ويبعت للأدمن على الشبكة.

import 'package:flutter/services.dart';

class AppUsage {
  final String packageName;
  final String label;
  final int bytes;
  const AppUsage(this.packageName, this.label, this.bytes);
}

class WifiInfo {
  final int linkSpeedMbps;
  final int rssi;
  final String? ssid;
  const WifiInfo({required this.linkSpeedMbps, required this.rssi, this.ssid});
}

class NativeUsage {
  static const MethodChannel _channel = MethodChannel('com.ghonim.topnet/usage');

  static Future<bool> hasPermission() async {
    try {
      final v = await _channel.invokeMethod<bool>('hasUsagePermission');
      return v ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> openSettings() async {
    try {
      await _channel.invokeMethod<void>('openUsageSettings');
    } on MissingPluginException {
      // على غير أندرويد مفيش حاجة نعملها
    }
  }

  static Future<int> wifiBytesSince(DateTime from) async {
    try {
      final v = await _channel.invokeMethod<num>('wifiBytesSince', {
        'fromMs': from.millisecondsSinceEpoch,
        'toMs': DateTime.now().millisecondsSinceEpoch,
      });
      return v?.toInt() ?? 0;
    } on MissingPluginException {
      return 0;
    }
  }

  static Future<List<AppUsage>> perAppWifiSince(DateTime from) async {
    try {
      final list = await _channel.invokeMethod<List<dynamic>>('perAppWifiSince', {
        'fromMs': from.millisecondsSinceEpoch,
        'toMs': DateTime.now().millisecondsSinceEpoch,
      });
      if (list == null) return const [];
      return list.map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        return AppUsage(
          (m['package'] as String?) ?? '',
          (m['label'] as String?) ?? '',
          (m['bytes'] as num?)?.toInt() ?? 0,
        );
      }).toList();
    } on MissingPluginException {
      return const [];
    }
  }

  static Future<WifiInfo?> wifiInfo() async {
    try {
      final m = await _channel.invokeMapMethod<String, dynamic>('wifiInfo');
      if (m == null) return null;
      return WifiInfo(
        linkSpeedMbps: (m['linkSpeedMbps'] as num?)?.toInt() ?? 0,
        rssi: (m['rssi'] as num?)?.toInt() ?? 0,
        ssid: m['ssid'] as String?,
      );
    } on MissingPluginException {
      return null;
    }
  }
}
