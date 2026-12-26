/// 全局配置：App 运行所需的常量与开关
/// 说明：MVP 阶段后端为简易服务，此处 baseUrl 可在打包/上线前改为正式域名。
/// 所有 AI 评测请求一律走 API(异步任务模型)，为后期对接 MQ 高并发后端预留。
library;

class AppConfig {
  AppConfig._();

  /// 应用名称
  static const String appName = '禾风每日一说';

  /// 版本号
  static const String version = '1.0.1';

  /// 后端主机地址（编译期可注入，无需改代码即可在服务器/本机间切换）
  /// - 默认：阿里云轻量服务器公网 IP（杭州，8090 后端）
  /// - 切回本机调试：flutter run --dart-define=EVAL_HOST=10.0.2.2
  static const String _host =
      String.fromEnvironment('EVAL_HOST', defaultValue: '121.41.103.151');

  /// 后端 API 基础地址（与 evalBaseUrl 同走 8090 根路径；旧 8080/api/v1 前缀已废弃）
  static const String apiBaseUrl = 'http://$_host:8090';

  /// 讯飞能力后端（口语评测 / 语音听写 / 语音合成），默认 8090
  static const String evalBaseUrl = 'http://$_host:8090';

  /// 对象存储上传地址（MVP 可先直传后端；大并发阶段替换为 OSS/对象存储预留接口）
  static const String uploadBaseUrl = 'http://$_host:8090';

  /// 异步任务轮询：首次延迟(ms)、间隔(ms)、最大轮询次数、单任务最长等待(秒)
  static const Duration pollInitialDelay = Duration(milliseconds: 800);
  static const Duration pollInterval = Duration(seconds: 2);
  static const int pollMaxAttempts = 120;
  static const Duration evaluationTimeout = Duration(minutes: 4);

  /// 请求超时
  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 30);

  /// 最短有效时长门槛（秒）：与后端 REJECT_MIN_SEC 对齐；不足该时长的命题/自由段落不参与评分。
  static const int minEvalSec = 30;

  /// 有效训练合格线（综合百分制）：达到该分才计为「有效训练」，刷次数不计。
  /// 暂定 60 分，待校准样本回归后按现有六维口径标定权威阈值。
  static const double qualifiedScore = 60.0;

  /// 本地数据库(Hive)的盒名
  static const String hiveBoxMaterials = 'materials'; // 素材缓存
  static const String hiveBoxRecords = 'training_records'; // 训练记录缓存
  static const String hiveBoxFavorites = 'favorites'; // 收藏

  /// 金句素材场景分类（最终PRD）
  static const List<String> materialCategories = [
    '人生感悟',
    '社交开场',
    '朋友聚会',
    '职场发言',
    '领导宴请',
    '升学致辞',
    '婚礼致辞',
  ];
}
