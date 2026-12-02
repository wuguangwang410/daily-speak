/// 静态金句素材数据：每日练嘴·金句素材库（MVP 阶段本地接入）
/// 覆盖最终PRD七大场景；后续可切换为后端 /materials 接口拉取。
library;

import '../models/material_item.dart';

class StaticMaterials {
  StaticMaterials._();

  static final List<MaterialItem> all = [
    // ===== 人生感悟 =====
    MaterialItem(
      id: 'g_001',
      title: '把日子过成自己想要的样子',
      category: MaterialCategory.life,
      content: '人生没有白走的路，每一步都算数。愿你面对平凡，仍有热爱；面对起伏，仍有从容。把日子过成自己想要的样子，把喜欢的事坚持成习惯。',
      readCount: 3286,
      updatedAt: DateTime(2026, 10, 1),
    ),
    MaterialItem(
      id: 'g_002',
      title: '真正的强大是温柔的坚定',
      category: MaterialCategory.life,
      content: '真正的强大，不是咄咄逼人，而是温柔的坚定。遇事能稳得住，遇人能容得下，遇难能扛得起。心中自有山川，脚下自有方向。',
      readCount: 2154,
      updatedAt: DateTime(2026, 10, 3),
    ),
    MaterialItem(
      id: 'g_003',
      title: '慢慢来，也是一种诚意',
      category: MaterialCategory.life,
      content: '别急着一次到达远方，先把脚下的每一步走稳。慢慢来，不是懈怠，而是对生活的诚意。所有的美好，都在你坚持的路上。',
      readCount: 1890,
      updatedAt: DateTime(2026, 10, 6),
    ),
    // ===== 社交开场 =====
    MaterialItem(
      id: 'g_004',
      title: '初次见面，如何自然破冰',
      category: MaterialCategory.socialOpen,
      content: '大家好，我是某某。今天能和大家坐在一起，我特别开心。与其说我来讲点什么，不如说我想多听听大家的想法。',
      readCount: 1420,
      updatedAt: DateTime(2026, 10, 2),
    ),
    MaterialItem(
      id: 'g_005',
      title: '让人舒服的开场白',
      category: MaterialCategory.socialOpen,
      content: '第一次见面的朋友，也许还不知道我是谁。没关系，先说一句：很高兴认识你。真诚，是最好用的开场白。',
      readCount: 1105,
      updatedAt: DateTime(2026, 10, 5),
    ),
    MaterialItem(
      id: 'g_006',
      title: '从共同话题聊起',
      category: MaterialCategory.socialOpen,
      content: '聊天不必一上来就谈大事。聊聊天气、聊聊路上的风景、聊聊大家都关心的小事，距离感自然就近了。',
      readCount: 987,
      updatedAt: DateTime(2026, 10, 8),
    ),
    // ===== 朋友聚会 =====
    MaterialItem(
      id: 'g_007',
      title: '老友相聚的开场',
      category: MaterialCategory.friends,
      content: '各位老友，许久不见，甚是想念。今天这顿酒，不为别的，就为咱们这份交情。我先干为敬，祝大家一切都好。',
      readCount: 1766,
      updatedAt: DateTime(2026, 10, 4),
    ),
    MaterialItem(
      id: 'g_008',
      title: '让聚会气氛热起来',
      category: MaterialCategory.friends,
      content: '好朋友聚在一起，最珍贵的不是吃什么，而是能放下防备说真话。今天咱们不谈工作，只谈开心，把烦恼先放一放。',
      readCount: 1230,
      updatedAt: DateTime(2026, 10, 7),
    ),
    MaterialItem(
      id: 'g_009',
      title: '感谢相聚的话',
      category: MaterialCategory.friends,
      content: '每一次相聚都值得珍惜，因为有些人、有些话，只在老朋友面前才说得出口。谢谢大家，让今天变得难忘。',
      readCount: 850,
      updatedAt: DateTime(2026, 10, 9),
    ),
    // ===== 职场发言 =====
    MaterialItem(
      id: 'g_010',
      title: '汇报工作有条理',
      category: MaterialCategory.workplace,
      content: '关于这项工作，我汇报三点：第一是进展，第二是问题，第三是下一步计划。先说结果，再讲过程，大家看得清楚，也更好决策。',
      readCount: 2401,
      updatedAt: DateTime(2026, 10, 1),
    ),
    MaterialItem(
      id: 'g_011',
      title: '会议发言不怯场',
      category: MaterialCategory.workplace,
      content: '针对这个话题，我谈一个观察和一个建议。观察是问题出在流程衔接，建议是把责任节点再明确一步。观点不一定对，供大家参考。',
      readCount: 1955,
      updatedAt: DateTime(2026, 10, 3),
    ),
    MaterialItem(
      id: 'g_012',
      title: '接受任务表态度',
      category: MaterialCategory.workplace,
      content: '这个任务我接下了。我会先明确目标，再拆解步骤，及时同步进度。有问题我第一时间反馈，力争按节点高质量完成。',
      readCount: 1680,
      updatedAt: DateTime(2026, 10, 6),
    ),
    // ===== 领导宴请 =====
    MaterialItem(
      id: 'g_013',
      title: '宴请领导的开场',
      category: MaterialCategory.treat,
      content: '领导，感谢您百忙之中赏光。今晚这顿饭是我的一点心意，更是向您请教的机会。我先敬您一杯，您随意，我干了。',
      readCount: 890,
      updatedAt: DateTime(2026, 10, 2),
    ),
    MaterialItem(
      id: 'g_014',
      title: '敬酒要说得真诚',
      category: MaterialCategory.treat,
      content: '敬领导一杯酒，不为别的，就为感谢您平日的指导和包容。跟着您做事，我学到的不只是业务，更是做人做事的分寸。',
      readCount: 765,
      updatedAt: DateTime(2026, 10, 5),
    ),
    MaterialItem(
      id: 'g_015',
      title: '宴请收尾的话',
      category: MaterialCategory.treat,
      content: '今天能陪领导聊这么多，我很受益。以后工作中有做得不到位的地方，还请领导多指正。祝领导身体康健，事业顺遂。',
      readCount: 640,
      updatedAt: DateTime(2026, 10, 8),
    ),
    // ===== 升学致辞 =====
    MaterialItem(
      id: 'g_016',
      title: '孩子升学宴致辞',
      category: MaterialCategory.education,
      content: '今天孩子考上心仪的学校，我们全家都很高兴。感谢各位亲友一路的关心和帮助。也愿孩子以此为新的起点，继续努力。',
      readCount: 720,
      updatedAt: DateTime(2026, 10, 4),
    ),
    MaterialItem(
      id: 'g_017',
      title: '金榜题名的祝福',
      category: MaterialCategory.education,
      content: '十年寒窗，一朝圆梦。今天这份录取通知书，是孩子努力的结果，也是全家人的骄傲。祝孩子前程似锦，也祝各位亲友万事如意。',
      readCount: 688,
      updatedAt: DateTime(2026, 10, 7),
    ),
    MaterialItem(
      id: 'g_018',
      title: '升学宴上答谢亲友',
      category: MaterialCategory.education,
      content: '亲友们的到来，让今天的喜事更圆满。你们的一路扶持，孩子都记在心里。希望大家常来，我们永远把这份情谊当宝。',
      readCount: 512,
      updatedAt: DateTime(2026, 10, 9),
    ),
    // ===== 婚礼致辞 =====
    MaterialItem(
      id: 'g_019',
      title: '婚礼证婚人致辞',
      category: MaterialCategory.wedding,
      content: '今天，我非常荣幸见证两位新人步入婚姻。婚姻是承诺，更是共同成长。愿你们相濡以沫，把日子过成诗，把爱进行到底。',
      readCount: 1502,
      updatedAt: DateTime(2026, 10, 2),
    ),
    MaterialItem(
      id: 'g_020',
      title: '新人答谢父母的话',
      category: MaterialCategory.wedding,
      content: '爸妈，今天我想当着大家的面说声谢谢。是你们的养育和付出，让我们有了今天。以后我们会常回家看你们，把你们照顾好。',
      readCount: 1344,
      updatedAt: DateTime(2026, 10, 5),
    ),
    MaterialItem(
      id: 'g_021',
      title: '婚礼开场祝福',
      category: MaterialCategory.wedding,
      content: '在座的朋友们，让我们把最热烈的掌声，送给今天最幸福的一对新人。祝他们白头偕老，永结同心。',
      readCount: 1120,
      updatedAt: DateTime(2026, 10, 8),
    ),
  ];

  /// 按分类筛选
  static List<MaterialItem> byCategory(MaterialCategory category) =>
      all.where((m) => m.category == category).toList();
}
