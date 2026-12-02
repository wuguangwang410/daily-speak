/// 静态金句数据：对齐高保真 Demo QUOTES 12 条（三维分类 + 双供给源）
/// 免费仅【人生感悟】等基础 4 条；其余会员解锁。
/// 来源：权威 Demo（docs/ui-demo/每日一说App演示.html）§11.4 金句三维分类。
library;

import '../models/quote.dart';

class QuoteData {
  QuoteData._();

  static const List<Quote> all = [
    Quote(
      id: 'q1',
      text: '最好的开场，是让人记住你这个人',
      why: '不堆砌漂亮话，先让对方听清你是谁、为什么在这里',
      scene: '公开演讲',
      ability: '言之有物',
      stage: '入门',
      free: true,
      source: QuoteSource.cms,
    ),
    Quote(
      id: 'q2',
      text: '三句话讲清一件事，比长篇大论更有力',
      why: '结论先行，理由跟上一，结尾收束——复杂的事也能说明白',
      scene: '职场',
      ability: '重点清晰',
      stage: '入门',
      free: true,
      source: QuoteSource.cms,
    ),
    Quote(
      id: 'q3',
      text: '把「你听明白了吗」换成「我说清楚了吗」',
      why: '责任主体从对方转到自己，共情换位的一句话改写',
      scene: '日常社交',
      ability: '共情换位',
      stage: '入门',
      free: true,
    ),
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
      id: 'q5',
      text: '话要短、情要真、人要稳',
      why: '宴请场合九字诀：短不失礼、真不动人、稳不压场',
      scene: '高端社交',
      ability: '生动得体',
      stage: '进阶',
    ),
    Quote(
      id: 'q6',
      text: '不抢新人风头，只送祝福温度',
      why: '婚礼致辞的分寸感：目光给新人，故事给自己，祝福给全场',
      scene: '家庭仪式',
      ability: '分寸·得体',
      stage: '进阶',
    ),
    Quote(
      id: 'q7',
      text: '成绩用数据说话，问题用方案回答',
      why: '述职两句框架：亮点有数字，不足有行动',
      scene: '职场',
      ability: '言之有物',
      stage: '进阶',
    ),
    Quote(
      id: 'q8',
      text: '先接住情绪，再打开话题',
      why: '聚会开场先回应现场氛围，再引入自己的内容',
      scene: '日常社交',
      ability: '倾听回应',
      stage: '进阶',
    ),
    Quote(
      id: 'q9',
      text: '敬酒词三段式：谢—情—愿',
      why: '感谢具体事、讲一段真情、送一个祝愿，30秒完成',
      scene: '高端社交',
      ability: '层次结构',
      stage: '高阶',
    ),
    Quote(
      id: 'q10',
      text: '结尾回扣开头，全场记住一句话',
      why: '首尾呼应+金句收束，是演讲记忆度的最大杠杆',
      scene: '公开演讲',
      ability: '概括提炼',
      stage: '高阶',
    ),
    Quote(
      id: 'q11',
      text: '父母致辞：先敬亲家，再谢来宾，落到孩子',
      why: '家庭仪式的顺序感即分寸感',
      scene: '家庭仪式',
      ability: '重点清晰',
      stage: '高阶',
    ),
    Quote(
      id: 'q12',
      text: '被追问时不辩解，先复述对方的问题',
      why: '竞聘答辩：复述赢得思考时间，也赢得「听懂了」的信任',
      scene: '职场',
      ability: '临场反应',
      stage: '高阶',
    ),
  ];

  static List<Quote> byScene(String scene) =>
      scene == '全部' ? all : all.where((q) => q.scene == scene).toList();
}
