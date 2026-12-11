import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'backend_api.dart';

class OfflineIndicatorMatch {
  final String category;
  final String riskLevel;

  const OfflineIndicatorMatch({
    required this.category,
    required this.riskLevel,
  });
}

class OfflineIntelligenceCache {
  OfflineIntelligenceCache._();

  static const _cacheKey = 'offline_fraud_intelligence_v1';
  static List<Map<String, dynamic>>? _indicators;
  static DateTime? _fetchedAt;

  static Future<void> _load() async {
    if (_indicators != null) return;
    final preferences = await SharedPreferences.getInstance();
    final cached = preferences.getString(_cacheKey);
    if (cached == null) {
      _indicators = [];
      return;
    }

    final decoded = jsonDecode(cached);
    if (decoded is! Map<String, dynamic> ||
        decoded['indicators'] is! List ||
        decoded['fetched_at'] is! String) {
      throw const FormatException(
          'Offline fraud-intelligence cache is invalid.');
    }
    final fetchedAt = DateTime.tryParse(decoded['fetched_at'] as String);
    if (fetchedAt == null) {
      throw const FormatException(
          'Offline fraud-intelligence cache timestamp is invalid.');
    }
    final rawIndicators = decoded['indicators'] as List;
    if (rawIndicators.any((item) => item is! Map<String, dynamic>)) {
      throw const FormatException(
          'Offline fraud-intelligence cache entries are invalid.');
    }
    final indicators = rawIndicators.cast<Map<String, dynamic>>().toList();
    if (indicators.any((item) => !_isValidIndicator(item))) {
      throw const FormatException(
          'Offline fraud-intelligence cache entry is invalid.');
    }
    _indicators = indicators;
    _fetchedAt = fetchedAt;
  }

  static Future<DateTime?> get fetchedAt async {
    await _load();
    return _fetchedAt;
  }

  static Future<int> get indicatorCount async {
    await _load();
    return _indicators!.length;
  }

  static Future<void> refresh() async {
    final response = await BackendApi.instance.offlineFraudIntelligence();
    final indicators = response['indicators'];
    final fetchedAtText = response['fetched_at'];
    if (indicators is! List || fetchedAtText is! String) {
      throw const FormatException(
          'Server returned an invalid offline intelligence feed.');
    }
    final fetchedAt = DateTime.tryParse(fetchedAtText);
    if (fetchedAt == null) {
      throw const FormatException(
          'Server returned an invalid intelligence timestamp.');
    }
    if (indicators.any((item) => item is! Map<String, dynamic>)) {
      throw const FormatException(
          'Server returned an invalid intelligence entry.');
    }
    final validIndicators = indicators.cast<Map<String, dynamic>>().toList(
          growable: false,
        );
    if (validIndicators.any((item) => !_isValidIndicator(item))) {
      throw const FormatException(
          'Server returned an invalid intelligence entry.');
    }
    final preferences = await SharedPreferences.getInstance();
    final serialized = jsonEncode({
      'fetched_at': fetchedAt.toUtc().toIso8601String(),
      'indicators': validIndicators,
    });
    if (!await preferences.setString(_cacheKey, serialized)) {
      throw StateError('Could not save offline fraud intelligence.');
    }
    _indicators = validIndicators;
    _fetchedAt = fetchedAt;
  }

  static bool _isValidIndicator(Map<String, dynamic> item) {
    final expiresAt = item['expires_at'];
    return const {
          'url',
          'phone',
          'account',
          'reference',
          'message',
          'merchant',
        }.contains(item['indicator_type']) &&
        item['digest'] is String &&
        RegExp(r'^[0-9a-f]{64}$').hasMatch(item['digest'] as String) &&
        item['category'] is String &&
        const {'low', 'medium', 'high'}.contains(item['risk_level']) &&
        (expiresAt == null ||
            (expiresAt is String && DateTime.tryParse(expiresAt) != null));
  }

  static Future<List<OfflineIndicatorMatch>> matchMessage(
      String message) async {
    await _load();
    final candidates = <String, Set<String>>{
      'url': _urlCandidates(message),
      'phone': _phoneCandidates(message),
      'account': _accountCandidates(message),
      'message': {message.trim().toLowerCase()},
    };
    final digests = <String>{};
    for (final entry in candidates.entries) {
      for (final value in entry.value) {
        digests.add(_digest(entry.key, value));
      }
    }
    final now = DateTime.now().toUtc();
    final matches = <OfflineIndicatorMatch>[];
    final seen = <String>{};
    for (final indicator in _indicators!) {
      final type = indicator['indicator_type'] as String;
      final digest = indicator['digest'] as String;
      final expiresAt = DateTime.tryParse(
        indicator['expires_at']?.toString() ?? '',
      );
      if (expiresAt != null && !expiresAt.toUtc().isAfter(now)) continue;
      if (!digests.contains(digest) || !seen.add('$type:$digest')) continue;
      matches.add(
        OfflineIndicatorMatch(
          category: indicator['category'] as String,
          riskLevel: indicator['risk_level'] as String,
        ),
      );
    }
    return matches;
  }

  static String _digest(String type, String value) => sha256
      .convert(utf8.encode('$type:${_normalize(type, value)}'))
      .toString();

  static String _normalize(String type, String value) {
    if (type == 'phone') {
      var digits = value.replaceAll(RegExp(r'\D'), '');
      if (digits.startsWith('251') && digits.length == 12) {
        digits = digits.substring(3);
      } else if (digits.startsWith('0') && digits.length == 10) {
        digits = digits.substring(1);
      }
      return digits;
    }
    if (type == 'account') {
      return value.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toLowerCase();
    }
    if (type == 'url') {
      return value.trim().toLowerCase().replaceFirst(RegExp(r'/+$'), '');
    }
    return value.trim().toLowerCase();
  }

  static Set<String> _urlCandidates(String text) {
    final values = <String>{};
    for (final match in RegExp(
      r"""(?:https?://|www\.)[^\s<>"']+""",
      caseSensitive: false,
    ).allMatches(text)) {
      final candidate = match.group(0)?.replaceAll(RegExp(r'[,!?;:.)]+$'), '');
      if (candidate != null && candidate.isNotEmpty) values.add(candidate);
    }
    return values;
  }

  static Set<String> _phoneCandidates(String text) {
    final values = <String>{};
    final pattern = RegExp(r'(?:\+?251[\s-]?)?0?[79](?:[\s-]?\d){8}');
    for (final match in pattern.allMatches(text)) {
      final candidate = match.group(0);
      if (candidate != null) {
        final normalized = _normalize('phone', candidate);
        if (RegExp(r'^[79]\d{8}$').hasMatch(normalized)) {
          values.add(normalized);
        }
      }
    }
    return values;
  }

  static Set<String> _accountCandidates(String text) {
    return RegExp(r'[A-Za-z0-9][A-Za-z0-9-]{5,}')
        .allMatches(text)
        .map((match) => match.group(0)!)
        .map((value) => _normalize('account', value))
        .where((value) => value.length >= 6)
        .toSet();
  }
}
