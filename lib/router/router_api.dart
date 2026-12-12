// واجهة مشتركة بين راوتر ZTE الحقيقي ووضع المحاكاة.

import 'package:hasatelnet/models.dart';
import 'package:hasatelnet/router/parental.dart';

class RouterProbe {
  final bool reachable;
  final bool authed;
  final String message;
  final List<String> pages;
  final List<String> log;

  const RouterProbe({
    required this.reachable,
    required this.authed,
    required this.message,
    this.pages = const [],
    this.log = const [],
  });
}

class BlockResult {
  final bool requested;
  final bool confirmed;
  final String message;
  final List<String> log;

  const BlockResult({
    required this.requested,
    required this.confirmed,
    required this.message,
    this.log = const [],
  });
}

abstract class RouterApi {
  Future<RouterProbe> probe();
  Future<List<RouterDevice>> devices();
  Future<BlockResult> setBlocked(String mac, bool blocked);

  /// حظر نت جهاز بجدول أيام وساعات من تحكم الوالدين.
  Future<BlockResult> setBan(BanRequest request);
  void dispose();
}

class RouterException implements Exception {
  final String message;
  final List<String> log;
  RouterException(this.message, [this.log = const []]);
  @override
  String toString() => message;
}
