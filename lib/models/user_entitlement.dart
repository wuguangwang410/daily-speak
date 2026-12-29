/// 用户会员/权益模型：MVP 阶段默认免费用户，可模拟会员
/// 对齐 PRD V3.0「免费 vs 会员双套标准」，第13天接真实会员/支付后替换。
library;

import 'evaluation_result.dart';

enum UserLevel { free, member }

class Entitlement {
  final UserLevel level;
  final List<String> unlockedCategories; // 已解锁素材分类
  final int goldQuota; // 金句每日额度（-1 不限）
  final int sceneQuota; // 场景每日额度
  final int aiQuota; // AI 生成每日额度

  const Entitlement({
    required this.level,
    required this.unlockedCategories,
    this.goldQuota = -1,
    this.sceneQuota = -1,
    this.aiQuota = -1,
  });

  bool get isMember => level == UserLevel.member;

  bool canAccessCategory(String category) =>
      unlockedCategories.contains(category);

  /// 免费用户权益（仅人生感悟）
  static const Entitlement free = Entitlement(
    level: UserLevel.free,
    unlockedCategories: ['人生感悟'],
    goldQuota: 3,
    sceneQuota: 2,
    aiQuota: 1,
  );

  /// 会员用户权益（全库解锁 + 无限额度）
  static const Entitlement member = Entitlement(
    level: UserLevel.member,
    unlockedCategories: [
      '人生感悟',
      '社交开场',
      '朋友小聚',
      '职场发言',
      '领导宴请',
      '升学致辞',
      '婚礼致辞',
    ],
  );
}

/// MVP 会话级用户状态（第13天接真实会员体系后替换）
/// 默认免费用户；调试期可将 isMember 临时置 true 模拟会员。
class AppSession {
  AppSession._();

  static Entitlement current = Entitlement.free;

  /// 会员到期时间（null = 未开通 / 未确认；过期后即使 level 为 member 也按免费处理）。
  static DateTime? memberExpireAt;

  /// 权益是否已被服务端确认过：启动从本地缓存恢复为 false；成功拉取服务端权益后置 true；
  /// 会话失效 / 回落免费时重置。请求失败不应把缓存当权威态，但也不直接据此降级。
  static bool profileConfirmed = false;

  /// 最近一次权益刷新失败的类别（unauthorized / network / server / parse / unknown），
  /// 仅记录非敏感类别，不含 token、凭据或个人资料。
  static String? lastRefreshError;

  /// 最近一次评测结果（诊断页/成长页读真实六维，替代写死数据）
  static AudioEvaluationResult? latestResult;

  static bool get isMember {
    if (!current.isMember) return false;
    if (memberExpireAt != null && memberExpireAt!.isBefore(DateTime.now())) return false;
    return true;
  }

  /// 从本地持久化 / 后端下发恢复会员态（level + 到期时间）。
  static void restoreProfile({required bool member, DateTime? expireAt}) {
    current = member ? Entitlement.member : Entitlement.free;
    memberExpireAt = expireAt;
  }

  // ===== V3.1 双赛道额度（真实余量由后端 /quota 下发，本地值仅作兜底）=====

  /// 会员：每日临场深度诊断额度（固定 12 次，凌晨 0 点重置）
  static int deepDiagDailyQuota = 12;

  /// 免费：每日跟读评测次数（固定 3 次）
  static int followReadFreeDailyQuota = 3;

  /// 当日已消耗的深度诊断次数
  static int deepDiagUsedToday = 0;

  /// 当日已消耗的跟读评测次数
  static int followReadUsedToday = 0;

  /// 是否已成功从后端拿到过真实额度
  static bool quotaFromServer = false;

  /// 额度归属日期，跨天自动清零
  static String _quotaDay = _todayKey();

  static String _todayKey() {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  /// 跨天检查：任何读额度的地方先调一次
  static void rollQuotaIfNewDay() {
    final k = _todayKey();
    if (k != _quotaDay) {
      _quotaDay = k;
      deepDiagUsedToday = 0;
      followReadUsedToday = 0;
    }
  }

  static int get deepDiagRemain {
    rollQuotaIfNewDay();
    return (deepDiagDailyQuota - deepDiagUsedToday).clamp(0, deepDiagDailyQuota);
  }

  static int get followReadRemain {
    rollQuotaIfNewDay();
    return (followReadFreeDailyQuota - followReadUsedToday).clamp(0, followReadFreeDailyQuota);
  }

  /// 消耗 1 次深度诊断额度，返回是否成功
  static bool consumeDeepDiag() {
    rollQuotaIfNewDay();
    if (!isMember || deepDiagRemain <= 0) return false;
    deepDiagUsedToday += 1;
    return true;
  }

  /// 消耗 1 次跟读评测次数，返回是否成功
  static bool consumeFollowRead() {
    rollQuotaIfNewDay();
    if (isMember) return true; // 会员不限
    if (followReadRemain <= 0) return false;
    followReadUsedToday += 1;
    return true;
  }

  /// 同步后端下发的真实额度（/quota 与 /quota/consume 返回体）
  /// 结构：{date, followRead:{used,quota,remain,unlimited}, deepDiag:{...}}
  static void applyQuota(Map<String, dynamic> d) {
    final date = d['date'];
    if (date is String && date.isNotEmpty) _quotaDay = date;

    final fr = d['followRead'];
    if (fr is Map) {
      final q = (fr['quota'] as num?)?.toInt();
      final u = (fr['used'] as num?)?.toInt();
      if (q != null && q >= 0) followReadFreeDailyQuota = q;
      if (u != null) followReadUsedToday = u;
    }

    final dd = d['deepDiag'];
    if (dd is Map) {
      final q = (dd['quota'] as num?)?.toInt();
      final u = (dd['used'] as num?)?.toInt();
      if (q != null && q >= 0) deepDiagDailyQuota = q;
      if (u != null) deepDiagUsedToday = u;
    }
    quotaFromServer = true;
  }

  /// 退出登录 / 会话失效时：回落免费态并清当日用量，避免上一会话会员态残留到下一个账号。
  static void resetToFree() {
    current = Entitlement.free;
    memberExpireAt = null;
    deepDiagUsedToday = 0;
    followReadUsedToday = 0;
    quotaFromServer = false;
    profileConfirmed = false;
    lastRefreshError = null;
    _quotaDay = _todayKey();
  }
}
