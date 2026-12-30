/// 静态金句数据：对齐高保真 Demo QUOTES（三维分类 + 双供给源）
/// 免费仅【人生感悟】等基础条目；其余会员解锁。
/// 来源：权威 Demo（docs/ui-demo/每日一说App演示.html）§11.4 金句三维分类。
/// 口径：已剔除无可考出处的自编要领句；带结构标签的为框架训练口诀范本（走法提示，非名人名言）。
library;

import '../models/quote.dart';

class QuoteData {
  QuoteData._();

  static const List<Quote> all = [
    Quote(
      id: 'q4',
      text: '默默认真，懂得回应，借得四两',
      why: '从积累到表达，把肚子里的分寸炼成底气',
      scene: '人生感悟',
      ability: '言之有理',
      stage: '入门',
      free: true,
    ),
    Quote(
      id: 'q9',
      text: '敬酒词三段式：谢—情—愿',
      why: '感谢具体事、讲一段真情、送一个祝愿，30秒完成',
      scene: '领导宴请',
      ability: '层次结构',
      stage: '高阶',
      structure: 's6',
    ),
    Quote(
      id: 'q10',
      text: '结尾回扣开头，全场记住一句话',
      why: '首尾呼应+金句收束，是演讲记忆度的最大杠杆',
      scene: '职场发言',
      ability: '概括提炼',
      stage: '高阶',
      structure: 's11',
    ),
    Quote(
      id: 'q11',
      text: '父母致辞：先敬亲家，再谢来宾，落到孩子',
      why: '家庭仪式的顺序感即分寸感',
      scene: '婚礼致辞',
      ability: '重点清晰',
      stage: '高阶',
      structure: 's5',
    ),
    Quote(
      id: 'q12',
      text: '被追问时不辩解，先复述对方的问题',
      why: '竞聘答辩：复述赢得思考时间，也赢得「听懂了」的信任',
      scene: '职场发言',
      ability: '临场反应',
      stage: '高阶',
      structure: 's7',
    ),
    // 以下为结构框架补写范本：口诀式提示，对齐框架走法
    Quote(
      id: 'f_s1',
      text: '先把结论摆前面，再分两三点讲依据，最后一句话收住',
      why: '结论先行、分点支撑、结尾不拖泥带水。',
      scene: '职场发言',
      ability: '重点清晰',
      stage: '入门',
      free: true,
      source: QuoteSource.cms,
      structure: 's1',
    ),
    Quote(
      id: 'f_s2',
      text: '先亮出观点，再讲理由，举一个具体例子作证',
      why: '观点不空转，理由跟上，例子落地让人信服。',
      scene: '职场发言',
      ability: '言之有物',
      stage: '进阶',
      source: QuoteSource.cms,
      structure: 's2',
    ),
    Quote(
      id: 'q13',
      text: '先说卡在哪，再讲为什么，最后给怎么办',
      why: '遇到问题不绕弯，点出症结、分析缘由，落到能执行的办法。',
      scene: '职场发言',
      ability: '重点清晰',
      stage: '进阶',
      source: QuoteSource.cms,
      structure: 's3',
    ),
    Quote(
      id: 'q14',
      text: '从前怎样，现在怎样，往后打算怎样',
      why: '按时间先后把经历和安排讲清楚，不乱跳、不落下。',
      scene: '职场发言',
      ability: '重点清晰',
      stage: '入门',
      free: true,
      source: QuoteSource.cms,
      structure: 's4',
    ),
    Quote(
      id: 'q15',
      text: '两边都摆出来，各说依据，再讲为什么选这个',
      why: '不回避另一面，讲清各自理由，最后说明取舍。',
      scene: '职场发言',
      ability: '言之有物',
      stage: '进阶',
      source: QuoteSource.cms,
      structure: 's8',
    ),
    Quote(
      id: 'q16',
      text: '先看表面是什么，再想背后为什么，最后落到结论',
      why: '一层往深处走，结论从前面的分析推出来，不悬空。',
      scene: '职场发言',
      ability: '言之有理',
      stage: '进阶',
      source: QuoteSource.cms,
      structure: 's9',
    ),
    Quote(
      id: 'q17',
      text: '什么处境、碰到什么难处、怎么转过来、最后悟出什么',
      why: '按情境到启示讲一段经历，结尾落到一句感悟。',
      scene: '人生感悟',
      ability: '生动得体',
      stage: '高阶',
      source: QuoteSource.cms,
      structure: 's10',
    ),
  ];

  static List<Quote> byScene(String scene) =>
      scene == '全部' ? all : all.where((q) => q.scene == scene).toList();
}
