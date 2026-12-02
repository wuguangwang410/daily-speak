/// 古诗词模型：素材库第四类（type=poem）。
/// 双维度分类：维度一 朝代/诗人，维度二 年级（一首可挂多个年级）。
/// 复用现有范读链路：真人领读优先，AI 合成兜底；收藏/背记走 FavoriteService。
library;

class Poem {
  final String id;
  final String title; // 诗题/词牌题名
  final String poet; // 诗人
  final String dynasty; // 朝代：先秦/汉/魏晋/唐/宋/元/明/清…
  final List<String> grade; // 年级：小学 / 初一 / 初二 / 初三 / 高一 / 高二 / 高三，可多选
  final String genre; // 体裁：五言绝句/七言律诗/词/曲…
  final String content; // 诗文原文
  final String annotation; // 注释
  final String translation; // 译文
  final String appreciation; // 作品赏析
  final String keyLines; // 名句考点
  final bool free; // 免费/会员
  final String? audioUrl; // 专家领读音频（为空走 AI 合成范读）
  final String? aiAudioUrlF; // AI 预合成女声成品
  final String? aiAudioUrlM; // AI 预合成男声成品

  const Poem({
    required this.id,
    required this.title,
    required this.poet,
    required this.dynasty,
    required this.grade,
    required this.genre,
    required this.content,
    this.annotation = '',
    this.translation = '',
    this.appreciation = '',
    this.keyLines = '',
    this.free = false,
    this.audioUrl,
    this.aiAudioUrlF,
    this.aiAudioUrlM,
  });

  /// 有专家领读音频（非空且非空白）
  bool get hasExpertAudio => audioUrl != null && audioUrl!.trim().isNotEmpty;

  /// 年级标签拼接（用于卡片摘要）
  String get gradeLabel => grade.join(' · ');
}
