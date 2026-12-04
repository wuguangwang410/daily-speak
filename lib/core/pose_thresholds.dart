/// 体态评分阈值与权重配置（集中管理，便于标定后一次性替换）。
/// V2（方案审定稿）：新增体态专项分权重、可见率/缺检阈值、手势事件检测参数、
/// 表情分场景阈值；原先硬编码的 15°/0.5/0.6/0.3/手势阈值全部迁入本文件。
/// 注意：以下所有数值均为【待标定】占位常量，禁止当作最终值。
/// 标定方式：收集 30–50 条分层样本（性别/身高/镜头距离/全身半身/室内外光线），
/// 用 ICC 或 Bland–Altman 评估后由主理人统一替换，并写版本号。
library;

class PoseThresholds {
  PoseThresholds._();

  // =============== 肢体四项阈值（待标定） ===============
  /// 躯干倾角（度）：优秀 <3 / 合格 3–6 / 需改进 >6
  static const double torsoTiltExcellent = 3.0;
  static const double torsoTiltPass = 6.0;

  /// 肩线倾斜度（%）：优秀 <3 / 合格 3–6 / 需改进 >6
  static const double shoulderSlopeExcellent = 3.0;
  static const double shoulderSlopePass = 6.0;

  /// 头部前倾角（度）：优秀 <10 / 合格 10–18 / 需改进 >18
  static const double forwardHeadExcellent = 10.0;
  static const double forwardHeadPass = 18.0;

  /// 身体晃动幅度（%画面宽度）：优秀 <2 / 合格 2–4 / 需改进 >4
  static const double swayExcellent = 2.0;
  static const double swayPass = 4.0;

  // =============== 肢体语言分内部权重 ===============
  static const double wTorso = 0.35;
  static const double wShoulder = 0.25;
  static const double wHead = 0.20;
  static const double wSway = 0.20;

  // =============== 体态专项分权重（V2：五项加权，情绪感染力不进综合） ===============
  static const double wEye = 0.25;
  static const double wExpr = 0.20;
  static const double wBody = 0.35;
  static const double wGesture = 0.20;

  // =============== 取景与有效帧规则 ===============
  /// 髋部可见度阈值（<0.5 该帧不参与躯干/晃动指标）
  static const double hipVisibility = 0.5;
  /// 耳部可见度阈值（头部前倾前置）
  static const double earVisibility = 0.5;
  /// 全片有效帧占比低于该值 → 判定「取景不合格」（不评 0 分）
  static const double validFrameRatioMin = 0.6;
  /// 肩宽小于该值（归一化坐标）→ 该帧丢弃（肩线倾斜计算）
  static const double shoulderWidthMin = 0.01;

  // =============== 缺检可见率阈值（缺检 → N/A，不出分） ===============
  /// 人脸可见率 < 50% → 眼神/表情 N/A
  static const double faceVisibleRatioMin = 0.5;
  /// 手部关键点可见率 < 60% → 手势 N/A
  static const double handVisibleRatioMin = 0.6;
  /// 人脸可见率 ≥ 0.5 置信 ok，否则 low
  static const double faceConfidenceRatio = 0.5;

  // =============== 眼神（头部朝向代理，非真实视线） ===============
  /// 转头角阈值：|headEulerAngleY| ≤ 15° 视为看向镜头
  static const double lookTurnMaxDeg = 15.0;
  /// 俯仰角阈值：|headEulerAngleX| ≤ 15° 才算看镜头（新增，抓「低头看稿」）
  static const double lookPitchMaxDeg = 15.0;
  /// 看镜头占比达标线（报告展示）
  static const double lookRatioPass = 0.70;

  // =============== 表情分类与表情分（分场景） ===============
  /// 微笑概率阈值：smilingProbability > 0.5 → 微笑
  static const double smileProbMin = 0.5;
  /// 惊讶：双眼开度均值 > 0.6 且 不笑（缺嘴张，近似判据）
  static const double surpriseEyeOpenMin = 0.6;
  static const double surpriseNoSmileMax = 0.3;

  /// 中性占比达标线：正式/严肃场景更宽松，轻松场景更严格（待标定）
  static const double neutralRatioPassFormal = 0.85;
  static const double neutralRatioPassCasual = 0.70;

  /// 微笑比例目标：正式场景 5% 即达标，轻松场景 20% 达标（待标定）
  static const double smileTargetFormal = 0.05;
  static const double smileTargetCasual = 0.20;

  /// 表情分权重：微笑比例 0.4 + 变化丰富度 0.4 + 负向表情惩罚 0.2
  static const double wExprSmile = 0.4;
  static const double wExprRich = 0.4;
  static const double wExprNeg = 0.2;

  // =============== 手势事件检测（替代「帧率假值」） ===============
  /// 手势专项抽帧间隔（10fps）；主循环 5fps 时按轨迹近似
  static const int gestureIntervalMs = 100;
  /// 单次位移阈值：> 0.15×肩宽 记一次候选峰值
  static const double gestureDispRatio = 0.15;
  /// 相邻峰值最小间隔（秒）：> 0.5s 才算新的一次手势事件
  static const double gestureMinIntervalSec = 0.5;
  /// 手势频次达标区间（次/分）
  static const double gestureMinPerMin = 3.0;
  static const double gestureMaxPerMin = 8.0;
  /// 手势运动能量达标线（相对肩宽归一化）
  static const double gestureEnergyMin = 0.15;

  // =============== 视频拒答条件（beta，待标定） ===============
  /// 视频最短有效时长（秒）：与后端音频 minEvalSec 对齐；不足该时长提示录满重录。
  static const double videoMinSec = 30.0;
  /// 多人入镜帧占比上限：超过该比例判「多人入镜」，提示单人出镜重录。
  static const double multiFaceRatioMax = 0.2;

  // =============== CV 质量分（beta，待语料回归） ===============
  /// 五要素权重：可见率 0.30 / 光照 0.20 / 清晰度 0.20 / 角度 0.20 / 稳定 0.10
  static const double wCvVisibility = 0.30;
  static const double wCvLight = 0.20;
  static const double wCvClarity = 0.20;
  static const double wCvAngle = 0.20;
  static const double wCvStable = 0.10;

  /// 光照/清晰度暂无直出信号，beta 先按中性 60 占位；待补亮度/模糊检测因子后替换。
  static const double cvLightFallback = 60.0;
  static const double cvClarityFallback = 60.0;

  /// 置信档阈值（与后端 postureConfidence 对齐）：≥80 high / ≥60 medium / ≥40 low / 其余 na
  static const double cvHighMin = 80.0;
  static const double cvMediumMin = 60.0;
  static const double cvLowMin = 40.0;

  /// 端侧 CV 模型/规则版本号（口径追溯用；规则调整时升版）
  static const String cvModelVersion = 'pose-cv-v1-20261204';
}
