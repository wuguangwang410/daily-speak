/// 素材数据模型：每日练嘴·金句素材库（最终PRD 七大场景）
library;

/// 金句素材场景分类
enum MaterialCategory {
  life('人生感悟'),
  socialOpen('社交开场'),
  friends('朋友聚会'),
  workplace('职场发言'),
  treat('领导宴请'),
  education('升学致辞'),
  wedding('婚礼致辞');

  const MaterialCategory(this.label);
  final String label;
}

class MaterialItem {
  final String id;
  final String title;
  final MaterialCategory category;
  final String content; // 稿件正文
  final String? audioUrl; // 范文音频地址
  final int readCount; // 浏览量
  final DateTime updatedAt;

  const MaterialItem({
    required this.id,
    required this.title,
    required this.category,
    required this.content,
    this.audioUrl,
    this.readCount = 0,
    required this.updatedAt,
  });

  factory MaterialItem.fromJson(Map<String, dynamic> json) {
    return MaterialItem(
      id: json['id'] as String,
      title: json['title'] as String,
      category: _categoryFrom(json['category'] as String?),
      content: json['content'] as String? ?? '',
      audioUrl: json['audioUrl'] as String?,
      readCount: (json['readCount'] as num?)?.toInt() ?? 0,
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  static MaterialCategory _categoryFrom(String? v) {
    for (final c in MaterialCategory.values) {
      if (c.name == v || c.label == v) return c;
    }
    return MaterialCategory.life;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category.name,
        'content': content,
        'audioUrl': audioUrl,
        'readCount': readCount,
        'updatedAt': updatedAt.toIso8601String(),
      };
}
