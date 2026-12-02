/// 名人口才案例模型：案例库 + 逐句解析 + 复述训练
library;

/// 逐句解析行
class CaseLine {
  final String text; // 原句
  final String highlight; // 亮点解读
  final int dimIndex; // 六维归属：0内容 1逻辑 2语言 3声音 4体态 5互动
  final double score; // 该句示范分 0-100
  const CaseLine({required this.text, required this.highlight, required this.dimIndex, required this.score});
}

class SpeechCase {
  final String id;
  final String title;
  final String author;
  final String scene; // 使用场景
  final int learners; // 学习人数
  final String intro; // 案例导读
  final String excerpt; // 精读片段
  final List<CaseLine> lines; // 逐句解析
  final bool free; // 免费/会员
  final String? audioUrl; // 专家领读音频地址（后台配置；为空走 AI 合成范读）
  final String? aiAudioUrlF; // AI 预合成女声成品（后台预热；真人优先时的次选）
  final String? aiAudioUrlM; // AI 预合成男声成品
  const SpeechCase({
    required this.id,
    required this.title,
    required this.author,
    required this.scene,
    required this.learners,
    required this.intro,
    required this.excerpt,
    required this.lines,
    required this.free,
    this.audioUrl,
    this.aiAudioUrlF,
    this.aiAudioUrlM,
  });

  /// 有专家领读音频（非空且非空白）
  bool get hasExpertAudio => audioUrl != null && audioUrl!.trim().isNotEmpty;
}
