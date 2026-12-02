/// 金句模型：对齐高保真 Demo QUOTES（三维分类：场景轴 × 能力轴 × 阶段轴）
/// 对应 PRD V3.0 §11.4 金句三维分类体系；source 体现 V3.0 素材双供给源。
library;

/// 素材双供给源（PRD V3.0）：团队 CMS 内容 / AI 生成内容
enum QuoteSource { cms, ai }

class Quote {
  final String id;
  final String text;
  final String why; // 一句话解读
  final String scene; // 场景轴：公开演讲/职场/日常社交/人生感悟/高端社交/家庭仪式
  final String ability; // 能力轴：言之有物/重点清晰/共情换位/生动得体等
  final String stage; // 阶段轴：入门/进阶/高阶
  final bool free; // 免费用户可练（免费仅【人生感悟】等基础）
  final QuoteSource source;
  final String? audioUrl; // 专家领读音频地址（后台配置；为空走 AI 合成范读）
  final String? aiAudioUrlF; // AI 预合成女声成品（后台预热；真人优先时的次选）
  final String? aiAudioUrlM; // AI 预合成男声成品
  final String kind; // 素材种类：quote 金句 / material 长文稿（金句库混排，卡片区分）

  const Quote({
    required this.id,
    required this.text,
    required this.why,
    required this.scene,
    required this.ability,
    required this.stage,
    this.free = false,
    this.source = QuoteSource.ai,
    this.audioUrl,
    this.aiAudioUrlF,
    this.aiAudioUrlM,
    this.kind = 'quote',
  });

  bool get isCms => source == QuoteSource.cms;

  /// 是否长文稿（整篇练嘴稿）
  bool get isMaterial => kind == 'material';

  /// 有专家领读音频（非空且非空白）
  bool get hasExpertAudio => audioUrl != null && audioUrl!.trim().isNotEmpty;
}
