/// 学习库条目模型：收藏 + 背记状态。
/// - 收藏入库：fav=true，memorized=false（状态：未背）
/// - 标记已背熟：memorized=true（同时 fav=true，状态：已背）
/// - 取消收藏：仅清 fav；若已背熟则保留条目（不删背记记录）
library;

class FavoriteEntry {
  final String type; // FavoriteService.typeQuote / typeCase
  final String id;
  final String title; // 标题（案例标题 / 金句正文摘要）
  final String text; // 可朗读正文
  final bool fav; // 是否收藏
  final bool memorized; // 是否已背熟
  final DateTime savedAt; // 收录时间
  final DateTime? memorizedAt; // 标记已背熟时间

  const FavoriteEntry({
    required this.type,
    required this.id,
    required this.title,
    required this.text,
    required this.fav,
    required this.memorized,
    required this.savedAt,
    this.memorizedAt,
  });

  /// 展示状态文案
  String get statusLabel => memorized ? '已背' : '未背';

  FavoriteEntry copyWith({
    bool? fav,
    bool? memorized,
    String? title,
    String? text,
    DateTime? memorizedAt,
  }) {
    return FavoriteEntry(
      type: type,
      id: id,
      title: title ?? this.title,
      text: text ?? this.text,
      fav: fav ?? this.fav,
      memorized: memorized ?? this.memorized,
      savedAt: savedAt,
      memorizedAt: memorizedAt ?? this.memorizedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'type': type,
        'id': id,
        'title': title,
        'text': text,
        'fav': fav,
        'memorized': memorized,
        'savedAt': savedAt.toIso8601String(),
        'memorizedAt': memorizedAt?.toIso8601String(),
      };

  factory FavoriteEntry.fromMap(Map<dynamic, dynamic> m) => FavoriteEntry(
        type: '${m['type'] ?? ''}',
        id: '${m['id'] ?? ''}',
        title: '${m['title'] ?? ''}',
        text: '${m['text'] ?? ''}',
        fav: m['fav'] == true,
        memorized: m['memorized'] == true,
        savedAt: DateTime.tryParse('${m['savedAt'] ?? ''}') ?? DateTime.now(),
        memorizedAt: DateTime.tryParse('${m['memorizedAt'] ?? ''}'),
      );
}
