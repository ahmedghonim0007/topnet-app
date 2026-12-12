// حماية الحساب: PBKDF2-HMAC-SHA256 بمِلح عشوائي لكل حساب.

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// عدد اللفات في PBKDF2. الاختبارات بتنزّله عشان تبقى سريعة.
int kHashIterations = 120000;

class PasswordCheck {
  final bool ok;
  final String? error;
  final int strength; // 0..4
  const PasswordCheck(this.ok, this.error, this.strength);
}

PasswordCheck checkPassword(String password) {
  if (password.length < 8) {
    return const PasswordCheck(false, 'كلمة السر لازم 8 حروف أو أرقام على الأقل', 0);
  }
  final hasLetter = password.contains(RegExp(r'[A-Za-z]'));
  final hasDigit = password.contains(RegExp(r'[0-9]'));
  if (!hasLetter || !hasDigit) {
    return const PasswordCheck(false, 'خليها فيها حروف وأرقام مع بعض', 1);
  }
  var score = 2;
  if (password.length >= 12) score++;
  if (password.contains(RegExp(r'[^A-Za-z0-9]'))) score++;
  return PasswordCheck(true, null, score.clamp(0, 4));
}

String newSalt() {
  final rnd = Random.secure();
  final bytes = Uint8List(16);
  for (var i = 0; i < bytes.length; i++) {
    bytes[i] = rnd.nextInt(256);
  }
  return base64Url.encode(bytes);
}

String hashPassword(String password, String salt) {
  final saltBytes = base64Url.decode(salt);
  final derived = pbkdf2(utf8.encode(password), saltBytes, kHashIterations, 32);
  return base64Url.encode(derived);
}

bool verifyPassword(String password, String salt, String expectedHash) {
  final actual = hashPassword(password, salt);
  if (actual.length != expectedHash.length) return false;
  var diff = 0;
  for (var i = 0; i < actual.length; i++) {
    diff |= actual.codeUnitAt(i) ^ expectedHash.codeUnitAt(i);
  }
  return diff == 0;
}

List<int> pbkdf2(List<int> password, List<int> salt, int iterations, int keyLength) {
  final hmac = Hmac(sha256, password);
  final out = <int>[];
  var block = 1;
  while (out.length < keyLength) {
    final first = <int>[...salt, (block >> 24) & 0xff, (block >> 16) & 0xff, (block >> 8) & 0xff, block & 0xff];
    var u = hmac.convert(first).bytes;
    final acc = List<int>.from(u);
    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < acc.length; j++) {
        acc[j] ^= u[j];
      }
    }
    out.addAll(acc);
    block++;
  }
  return out.sublist(0, keyLength);
}
