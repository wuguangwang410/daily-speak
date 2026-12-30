/// 素材服务（第 12 天 · CMS 双供给链路）
/// 远端 CMS 已发布素材优先；后端不可达时回退本地静态兜底，保证素材库不空。
/// 素材来源：运营录入(cms) / AI 生成(ai)，与后端 materials_store.json 对齐。
library;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/app_config.dart';
import '../data/case_data.dart';
import '../data/poem_data.dart';
import '../data/quote_data.dart';
import '../models/poem.dart';
import '../models/quote.dart';
import '../models/speech_case.dart';

class MaterialService {
  MaterialService._();

  static final Dio _dio = Dio(BaseOptions(
    baseUrl: AppConfig.evalBaseUrl,
    connectTimeout: const Duration(seconds: 6),
    receiveTimeout: const Duration(seconds: 6),
  ));

  static List<Quote> _quotes = QuoteData.all;
  static List<SpeechCase> _cases = kSpeechCases;
  static List<Poem> _poems = PoemData.all;

  /// 素材最终 7 场景：后端 /scenes 下发优先；后端不可达时回退本地默认。
  static List<String> _scenes = List.of(AppConfig.materialCategories);

  /// 进行中的拉取请求：并发进入素材页时复用同一请求，避免重复打后端。
  static Future<void>? _inflight;

  /// 测试开关：widget 测试环境置 false，跳过远端请求，避免遗留超时定时器；
  /// 生产环境默认 true。
  @visibleForTesting
  static bool remoteEnabled = true;

  static List<Quote> get quotes => List.unmodifiable(_quotes);
  static List<SpeechCase> get cases => List.unmodifiable(_cases);
  static List<Poem> get poems => List.unmodifiable(_poems);
  static List<String> get scenes => List.unmodifiable(_scenes);

  static List<Quote> quotesByScene(String scene) {
    if (scene == '全部') return quotes;
    return _quotes.where((q) => q.scene == scene).toList();
  }

  /// 按表达框架 id 筛选范本（结构专项打通 #276）。
  static List<Quote> quotesByStructure(String structureId) {
    if (structureId.isEmpty) return quotes;
    return _quotes.where((q) => q.structure == structureId).toList();
  }

  /// 线上素材优先；本地兜底范本中线上尚未收录的 id 追加补充，避免框架范本被整体覆盖后空态。
  static List<Quote> _mergeOnlineWithFallback(List<Quote> online) {
    final ids = online.map((q) => q.id).toSet();
    return [...online, ...QuoteData.all.where((q) => !ids.contains(q.id))];
  }

  /// 拉取已发布素材；成功覆盖缓存，失败保留本地静态兜底。
  /// 每次进入素材页都重新拉取，保证后台新增/审核发布后前端即时可见；
  /// 并发进入时复用同一进行中请求，不重复打后端。
  static Future<void> refresh() async {
    if (!remoteEnabled) return;
    if (_inflight != null) return _inflight;
    _inflight = _doRefresh();
    try {
      await _inflight;
    } finally {
      _inflight = null;
    }
  }

  static Future<void> _doRefresh() async {
    try {
      final sResp = await _dio.get<dynamic>('/scenes');
      final sList = _parseScenes(sResp.data);
      if (sList.isNotEmpty) _scenes = sList;
      final qResp = await _dio.get<dynamic>('/materials', queryParameters: {'type': 'quote'});
      final mResp = await _dio.get<dynamic>('/materials', queryParameters: {'type': 'material'});
      final cResp = await _dio.get<dynamic>('/materials', queryParameters: {'type': 'case'});
      final pResp = await _dio.get<dynamic>('/materials', queryParameters: {'type': 'poem'});
      final qList = _parseList(qResp.data);
      final mList = _parseList(mResp.data);
      final cList = _parseList(cResp.data);
      final pList = _parseList(pResp.data);
      if (qList.isNotEmpty) {
        final onlineQ = qList.map(_toQuote).toList();
        _quotes = _mergeOnlineWithFallback(onlineQ);
      }
      if (mList.isNotEmpty) _quotes = [..._quotes, ...mList.map(_toMaterialQuote)];
      if (cList.isNotEmpty) _cases = cList.map(_toCase).toList();
      if (pList.isNotEmpty) _poems = pList.map(_toPoem).toList();
    } catch (_) {
      // 后端不可达 → 保留静态兜底，不打断训练流程
    }
  }

  static List<Map<String, dynamic>> _parseList(dynamic data) {
    if (data is Map && data['items'] is List) {
      return (data['items'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }
    return [];
  }

  /// 场景列表：/scenes 返回 { items: ['人生感悟', ...] }，字符串数组。
  static List<String> _parseScenes(dynamic data) {
    if (data is Map && data['items'] is List) {
      return (data['items'] as List)
          .map((e) => e?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
    }
    return [];
  }

  static String _s(dynamic v) => v?.toString() ?? '';

  static Quote _toQuote(Map<String, dynamic> m) {
    final source = m['source'] == 'ai' ? QuoteSource.ai : QuoteSource.cms;
    final content = _s(m['content']);
    final title = _s(m['title']);
    final level = _s(m['level']);
    return Quote(
      id: _s(m['id']),
      text: content.isNotEmpty ? content : title,
      why: _s(m['why']),
      scene: _s(m['scene']),
      ability: _s(m['ability']),
      stage: level.isEmpty ? '入门' : level,
      free: m['free'] == true,
      source: source,
      painPoint: _s(m['painPoint']),
      goal: _s(m['goal']),
      structure: _s(m['structure']),
      author: _s(m['author']),
      audioUrl: _audioUrl(m),
      aiAudioUrlF: _aiAudio(m, 'aiAudioUrlF'),
      aiAudioUrlM: _aiAudio(m, 'aiAudioUrlM'),
    );
  }

  static String? _audioUrl(Map<String, dynamic> m) {
    final v = _s(m['audioUrl'] ?? m['audio_url']);
    return v.isEmpty ? null : v;
  }

  static String? _aiAudio(Map<String, dynamic> m, String key) {
    final v = _s(m[key]);
    return v.isEmpty ? null : v;
  }

  /// 长文稿（material）并入金句库混排：整篇正文作朗读参考稿，kind 标记便于卡片区分。
  static Quote _toMaterialQuote(Map<String, dynamic> m) {
    final content = _s(m['content']);
    final intro = _s(m['intro']);
    final excerpt = _s(m['excerpt']);
    final ability = _s(m['ability']);
    final level = _s(m['level']);
    return Quote(
      id: _s(m['id']),
      text: content.isNotEmpty ? content : _s(m['title']),
      why: intro.isNotEmpty ? intro : excerpt,
      scene: _s(m['scene']),
      ability: ability.isEmpty ? '言之有物' : ability,
      stage: level.isEmpty ? '入门' : level,
      free: m['free'] == true,
      source: m['source'] == 'ai' ? QuoteSource.ai : QuoteSource.cms,
      painPoint: _s(m['painPoint']),
      goal: _s(m['goal']),
      structure: _s(m['structure']),
      author: _s(m['author']),
      audioUrl: _audioUrl(m),
      aiAudioUrlF: _aiAudio(m, 'aiAudioUrlF'),
      aiAudioUrlM: _aiAudio(m, 'aiAudioUrlM'),
      kind: 'material',
    );
  }

  static SpeechCase _toCase(Map<String, dynamic> m) {
    final lines = (m['lines'] as List? ?? []).map((l) {
      final lm = Map<String, dynamic>.from(l as Map);
      return CaseLine(
        text: _s(lm['text']),
        highlight: _s(lm['highlight']),
        dimIndex: (lm['dimIndex'] as num?)?.toInt() ?? 0,
        score: (lm['score'] as num?)?.toDouble() ?? 0,
      );
    }).toList();
    return SpeechCase(
      id: _s(m['id']),
      title: _s(m['title']),
      author: _s(m['author']),
      scene: _s(m['scene']),
      learners: (m['learners'] as num?)?.toInt() ?? 0,
      intro: _s(m['intro']),
      excerpt: _s(m['excerpt']).isNotEmpty ? _s(m['excerpt']) : _s(m['content']),
      lines: lines,
      free: m['free'] == true,
      audioUrl: _audioUrl(m),
      aiAudioUrlF: _aiAudio(m, 'aiAudioUrlF'),
      aiAudioUrlM: _aiAudio(m, 'aiAudioUrlM'),
    );
  }

  /// 年级归一到标准 7 档：小学 / 初一 / 初二 / 初三 / 高一 / 高二 / 高三。
  /// 兼容「小学X年级、一~六年级、七年级/八年级/九年级、高X年级」等异写。
  static String _normGrade(String raw) {
    final g = raw.trim();
    if (g.isEmpty) return '';
    if (g.contains('小学') || RegExp(r'^[一二三四五六]年级$').hasMatch(g)) return '小学';
    if (g.contains('初一') || g.contains('七年级')) return '初一';
    if (g.contains('初二') || g.contains('八年级')) return '初二';
    if (g.contains('初三') || g.contains('九年级')) return '初三';
    if (g.contains('高一')) return '高一';
    if (g.contains('高二')) return '高二';
    if (g.contains('高三')) return '高三';
    return g;
  }

  static Poem _toPoem(Map<String, dynamic> m) {
    final grades = (m['grade'] as List? ?? [])
        .map((e) => _normGrade(_s(e)))
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    return Poem(
      id: _s(m['id']),
      title: _s(m['title']),
      poet: _s(m['poet']).isNotEmpty ? _s(m['poet']) : _s(m['author']),
      dynasty: _s(m['dynasty']),
      grade: grades,
      genre: _s(m['genre']),
      content: _s(m['content']),
      annotation: _s(m['annotation']),
      translation: _s(m['intro']),
      appreciation: _s(m['excerpt']),
      keyLines: _s(m['keyLines']).isNotEmpty ? _s(m['keyLines']) : _s(m['why']),
      free: m['free'] == true,
      audioUrl: _audioUrl(m),
      aiAudioUrlF: _aiAudio(m, 'aiAudioUrlF'),
      aiAudioUrlM: _aiAudio(m, 'aiAudioUrlM'),
    );
  }
}
