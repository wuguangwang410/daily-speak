/// 学习库服务（收藏 + 背记状态）：Hive 本地持久化，重启不丢。
/// 键前缀分库：`quote:<id>` / `case:<id>`，两类素材互不串。
/// 条目值为 Map（见 FavoriteEntry）；兼容旧版只存布尔 true 的历史数据。
/// 降级策略：Hive 初始化失败（如单元测试无平台通道）时退化为纯内存集合，不抛异常、不崩页面。
library;

import 'package:hive_flutter/hive_flutter.dart';

import '../models/favorite_entry.dart';
import 'sync_service.dart';

class FavoriteService {
  FavoriteService._();
  static final FavoriteService instance = FavoriteService._();

  static const String boxName = 'favorites';
  static const String typeQuote = 'quote';
  static const String typeCase = 'case';
  static const String typePoem = 'poem';

  Box<dynamic>? _box;

  /// 内存缓存：init 时从 Hive 载入，之后写操作同步更新，页面同步读取。
  final Map<String, FavoriteEntry> _cache = {};

  /// 待上报云端删除的键；push 成功后清空，失败保留待下次补传。
  final Set<String> _pendingRemoved = {};

  bool get _ready => _box != null;

  /// App 启动时调用一次；重复调用安全。
  Future<void> init() async {
    if (_ready) return;
    try {
      await Hive.initFlutter();
      _box = await Hive.openBox<dynamic>(boxName);
      for (final key in _box!.keys) {
        if (key is String) {
          final entry = _restore(key, _box!.get(key));
          if (entry != null) _cache[key] = entry;
        }
      }
    } catch (_) {
      // 无平台通道 / 存储不可用：降级内存，保持页面可用
      _box = null;
      _cache.clear();
    }
  }

  String _key(String type, String id) => '$type:$id';

  FavoriteEntry? _entry(String type, String id) => _cache[_key(type, id)];

  bool isFavorited(String type, String id) => _entry(type, id)?.fav ?? false;

  bool isMemorized(String type, String id) => _entry(type, id)?.memorized ?? false;

  /// 还原历史数据：旧版值为布尔 true → 视为收藏、未背。
  FavoriteEntry? _restore(String key, dynamic raw) {
    final parts = key.split(':');
    if (parts.length != 2) return null;
    if (raw == true) {
      return FavoriteEntry(
        type: parts[0],
        id: parts[1],
        title: '',
        text: '',
        fav: true,
        memorized: false,
        savedAt: DateTime.now(),
      );
    }
    if (raw is Map) return FavoriteEntry.fromMap(raw);
    return null;
  }

  Future<void> _persist(FavoriteEntry entry) async {
    await _box?.put(_key(entry.type, entry.id), entry.toMap());
    SyncService.schedulePush();
  }

  Future<void> _remove(String type, String id) async {
    final key = _key(type, id);
    _cache.remove(key);
    _pendingRemoved.add(key);
    await _box?.delete(key);
    SyncService.schedulePush();
  }

  /// 待上报云端删除的键（push 成功后由 [clearRemoved] 清空）。
  List<String> get pendingRemoved => _pendingRemoved.toList();

  /// 清空已成功上报的删除标记。
  void clearRemoved() => _pendingRemoved.clear();

  /// 切换收藏态，返回切换后是否已收藏。
  /// 取消收藏时：若已背熟则保留条目（仅清收藏标记），未背则彻底移出。
  Future<bool> toggleFavorite(
    String type,
    String id, {
    String title = '',
    String text = '',
  }) async {
    final existing = _entry(type, id);
    final nowFav = !(existing?.fav ?? false);

    if (nowFav) {
      final entry = FavoriteEntry(
        type: type,
        id: id,
        title: title.isNotEmpty ? title : (existing?.title ?? ''),
        text: text.isNotEmpty ? text : (existing?.text ?? ''),
        fav: true,
        memorized: existing?.memorized ?? false,
        savedAt: existing?.savedAt ?? DateTime.now(),
        memorizedAt: existing?.memorizedAt,
      );
      _pendingRemoved.remove(_key(type, id));
      _cache[_key(type, id)] = entry;
      await _persist(entry);
      return true;
    }

    // 取消收藏
    if (existing?.memorized ?? false) {
      // 已背熟：保留记录，只清收藏标记
      final kept = existing!.copyWith(fav: false);
      _cache[_key(type, id)] = kept;
      await _persist(kept);
    } else {
      await _remove(type, id);
    }
    return false;
  }

  /// 标记 / 取消已背熟，返回切换后是否已背。
  /// 标记已背熟时自动入库（收藏）；取消已背且未收藏则彻底移出。
  Future<bool> setMemorized(
    String type,
    String id,
    bool v, {
    String title = '',
    String text = '',
  }) async {
    final existing = _entry(type, id);
    if (v) {
      final entry = FavoriteEntry(
        type: type,
        id: id,
        title: title.isNotEmpty ? title : (existing?.title ?? ''),
        text: text.isNotEmpty ? text : (existing?.text ?? ''),
        fav: true,
        memorized: true,
        savedAt: existing?.savedAt ?? DateTime.now(),
        memorizedAt: DateTime.now(),
      );
      _pendingRemoved.remove(_key(type, id));
      _cache[_key(type, id)] = entry;
      await _persist(entry);
      return true;
    }

    // 取消已背
    if (existing == null) return false;
    if (existing.fav) {
      final kept = existing.copyWith(memorized: false, memorizedAt: null);
      _cache[_key(type, id)] = kept;
      await _persist(kept);
    } else {
      await _remove(type, id);
    }
    return false;
  }

  /// 云端收藏并入本地：同键保留本地，云端独有补入（#237）。
  Future<void> mergeFromCloud(Map<String, dynamic> cloud) async {
    cloud.forEach((k, raw) {
      if (_cache.containsKey(k)) return;
      if (raw is Map) {
        final e = FavoriteEntry.fromMap(raw);
        _cache[k] = e;
        _box?.put(k, e.toMap());
      }
    });
  }

  /// 本地全量收藏 map（上报云端用）。
  Map<String, dynamic> snapshotMap() =>
      _cache.map((k, e) => MapEntry(k, e.toMap()));

  /// 学习库全部条目（收藏或已背熟），按收录时间倒序。
  List<FavoriteEntry> entries({String? type}) {
    final list = _cache.values
        .where((e) => e.fav || e.memorized)
        .where((e) => type == null || e.type == type)
        .toList();
    list.sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return list;
  }

  /// 取某一类全部收藏 id（兼容旧接口；仅返回仍收藏的）。
  List<String> idsOf(String type) {
    return _cache.values
        .where((e) => e.type == type && e.fav)
        .map((e) => e.id)
        .toList();
  }

  /// 兼容旧调用：仅按收藏切换，不带标题正文。
  Future<bool> toggle(String type, String id) => toggleFavorite(type, id);
}
