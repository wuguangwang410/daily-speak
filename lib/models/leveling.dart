/// 成长段位与勋章规则（二期 V1，暂定口径，阈值待校准样本回归后标定）。
/// 说明：本期段位先按「有效训练累计次数」分档；后续可结合连续达标质量调整。
/// 勋章条件全部复用现有可测信号，不新增不可测指标。
library;

/// 一个成长段位
class Tier {
  final String id;
  final String label;

  /// 进入该段位所需累计有效训练次数。
  final int needQualified;
  const Tier({required this.id, required this.label, required this.needQualified});
}

/// L1–L5 成长路径（暂定讨论名，定稿可改）。
const List<Tier> kTiers = [
  Tier(id: 'l1', label: '敢开口', needQualified: 0),
  Tier(id: 'l2', label: '说清楚', needQualified: 5),
  Tier(id: 'l3', label: '有逻辑', needQualified: 15),
  Tier(id: 'l4', label: '有分量', needQualified: 30),
  Tier(id: 'l5', label: '有气场', needQualified: 50),
];

/// 勋章定义
class Badge {
  final String id;
  final String name;
  final String icon; // 演示用图标标识；后续接勋章图资源
  final String condition; // 未解锁时展示的达成条件
  final bool Function(LevelingSnapshot s) unlocked;
  const Badge({
    required this.id,
    required this.name,
    required this.icon,
    required this.condition,
    required this.unlocked,
  });
}

/// 计算勋章/段位所需的当前快照。
class LevelingSnapshot {
  final int totalCount; // 全部提交次数
  final int qualifiedCount; // 有效训练（达合格线）次数
  final int bestStreak; // 历史最长连续打卡天数
  const LevelingSnapshot({
    this.totalCount = 0,
    this.qualifiedCount = 0,
    this.bestStreak = 0,
  });
}

/// 当前段位下标：有效训练次数落档。
int tierIndexOf(LevelingSnapshot s) {
  var idx = 0;
  for (var i = 0; i < kTiers.length; i++) {
    if (s.qualifiedCount >= kTiers[i].needQualified) idx = i;
  }
  return idx;
}

/// 距下一段位还差的有效训练次数；已满级返回 0。
int qualifiedToNextTier(LevelingSnapshot s) {
  final idx = tierIndexOf(s);
  if (idx >= kTiers.length - 1) return 0;
  final next = kTiers[idx + 1];
  final gap = next.needQualified - s.qualifiedCount;
  return gap > 0 ? gap : 0;
}

/// 勋章清单：行为类 / 质量类 / 等级类。
/// 空话率类勋章待空话率信号入记录后再派生，本期先置未解锁占位。
List<Badge> kBadges(LevelingSnapshot s) => [
  Badge(
    id: 'first_open',
    name: '第一次开口',
    icon: '🎯',
    condition: '完成第一次有效训练',
    unlocked: (x) => x.totalCount >= 1,
  ),
  Badge(
    id: 'closed_loop_10',
    name: '闭环×10',
    icon: '🔁',
    condition: '累计完成 10 次训练',
    unlocked: (x) => x.totalCount >= 10,
  ),
  Badge(
    id: 'streak_7',
    name: '连续7天',
    icon: '📅',
    condition: '连续打卡满 7 天',
    unlocked: (x) => x.bestStreak >= 7,
  ),
  Badge(
    id: 'low_filler',
    name: '空话率<3%',
    icon: '✂️',
    condition: '一次训练空话率低于 3%（待信号接入）',
    unlocked: (x) => false,
  ),
  Badge(
    id: 'report_ready',
    name: '敢汇报',
    icon: '🏅',
    condition: '晋升到「有逻辑」段位',
    unlocked: (x) => tierIndexOf(x) >= 2,
  ),
];
