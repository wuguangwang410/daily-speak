/// 会员套餐模型：价格 / 标签 / 上下架均由后台 `/plans` 配置下发，前端不写死价格。
/// 对齐后端 plans_store.json 字段；接口不可达时由 PlanService 本地兜底。
library;

class PlanItem {
  final String planId;
  final String title;
  final String subtitle;
  final num price;
  final String currency;
  final String durationText;
  final num? periodMonths; // 有效月数；正数 = 月数，null/缺失 = 未配置
  final String perUnit;
  final String tag;
  final bool highlight;
  final bool enabled;
  final int sort;
  final List<String> benefits;

  const PlanItem({
    required this.planId,
    required this.title,
    required this.subtitle,
    required this.price,
    this.currency = '¥',
    this.durationText = '',
    this.periodMonths,
    this.perUnit = '',
    this.tag = '',
    this.highlight = false,
    this.enabled = true,
    this.sort = 99,
    this.benefits = const [],
  });

  factory PlanItem.fromJson(Map<String, dynamic> json) {
    final benefits = (json['benefits'] as List? ?? [])
        .map((e) => e?.toString().trim() ?? '')
        .where((e) => e.isNotEmpty)
        .toList();
    return PlanItem(
      planId: (json['planId'] as String?) ?? '',
      title: (json['title'] as String?) ?? '未命名套餐',
      subtitle: (json['subtitle'] as String?) ?? '',
      price: (json['price'] as num?) ?? 0,
      currency: (json['currency'] as String?) ?? '¥',
      durationText: (json['durationText'] as String?) ?? '',
      periodMonths: json['periodMonths'] as num?,
      perUnit: (json['perUnit'] as String?) ?? '',
      tag: (json['tag'] as String?) ?? '',
      highlight: json['highlight'] == true,
      enabled: json['enabled'] != false,
      sort: (json['sort'] as num?)?.toInt() ?? 99,
      benefits: benefits,
    );
  }

  /// 价格展示串，如 ¥298
  String get priceLabel => '$currency$price';
}
