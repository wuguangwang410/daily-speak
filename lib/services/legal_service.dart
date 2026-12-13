/// 协议服务：从后端拉取用户协议 / 隐私政策（含主体联系方式、更新时间）。
/// 后端不可达时回退本地兜底文本；本次会话成功加载后缓存，断网首次进入用兜底。
library;

import 'package:dio/dio.dart';

import '../core/app_config.dart';
import '../data/legal_documents.dart';

class LegalService {
  LegalService._();

  static final Dio _dio = Dio(BaseOptions(
    baseUrl: AppConfig.evalBaseUrl,
    connectTimeout: const Duration(seconds: 6),
    receiveTimeout: const Duration(seconds: 6),
  ));

  static final Map<String, LegalDoc> _cache = {};
  static LegalParty? _party;

  /// 前端 key（user / privacy）→ 后端 docs 键。
  static const Map<String, String> _docKeys = {
    'user': 'userAgreement',
    'privacy': 'privacyPolicy',
  };

  static LegalParty? get party => _party;

  /// 加载指定协议；失败返回本地兜底。
  static Future<LegalDoc> load(String? key) async {
    final k = key == 'privacy' ? 'privacy' : 'user';
    final cached = _cache[k];
    if (cached != null) return cached;

    try {
      final resp = await _dio.get<dynamic>('/legal');
      final data = resp.data is Map ? resp.data as Map : {};
      final partyRaw = data['party'];
      if (partyRaw is Map) _party = LegalParty.fromJson(partyRaw.cast<String, dynamic>());
      final docs = data['docs'];
      if (docs is Map) {
        for (final entry in _docKeys.entries) {
          final raw = docs[entry.value];
          if (raw is Map) {
            _cache[entry.key] = LegalDoc.fromJson(
              entry.key,
              raw.cast<String, dynamic>(),
            );
          }
        }
      }
      return _cache[k] ?? LegalDocuments.fallback(k);
    } catch (_) {
      return LegalDocuments.fallback(k);
    }
  }
}
