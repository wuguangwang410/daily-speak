/// 名人口才案例库数据（mock，对齐 Demo 案例库）
/// 商用注：名人演讲引用均为中文大意节选（供学习解析）；正式商用请自译/换原创以规避版权。
library;

import '../models/speech_case.dart';

const List<String> kDimNames = ['内容', '逻辑', '语言', '声音', '体态', '互动'];

const List<SpeechCase> kSpeechCases = [
  SpeechCase(
    id: 'c_dream',
    title: '我有一个梦想',
    author: '马丁·路德·金',
    scene: '公众演说',
    learners: 128000,
    free: true,
    intro: '以排比递进唤起共鸣的经典范本。',
    excerpt: '我梦想有一天，这个国家会站立起来，真正实现其信条的真谛……让自由之声从每座村庄、每个州、每座城市响彻。',
    lines: [
      CaseLine(text: '我梦想有一天，这个国家会站立起来。',
          highlight: '「我梦想」抛锚定题，主体立起', dimIndex: 0, score: 90),
      CaseLine(text: '真正实现其信条的真谛。',
          highlight: '用信条/真谛拉升立意高度', dimIndex: 1, score: 88),
      CaseLine(text: '让自由之声从每座村庄、每个州、每座城市响彻。',
          highlight: '村庄→州→城市三级递进，节奏推进', dimIndex: 2, score: 93),
    ],
  ),
  SpeechCase(
    id: 'c_gettysburg',
    title: '葛底斯堡演讲',
    author: '林肯',
    scene: '仪式致辞',
    learners: 96400,
    free: false,
    intro: '二百余字成千古名篇，极简控场。',
    excerpt: '我们在此立誓：让这些死者不至白白牺牲，让这个民有、民治、民享的政府永存于世。',
    lines: [
      CaseLine(text: '我们在此立誓。', highlight: '简短动词收束，掷地有声', dimIndex: 3, score: 91),
      CaseLine(text: '让这些死者不至白白牺牲。',
          highlight: '以死者之情动人心，情绪连接', dimIndex: 0, score: 89),
      CaseLine(text: '民有、民治、民享的政府。',
          highlight: '三字排比定音，成为传世之句', dimIndex: 2, score: 94),
    ],
  ),
  SpeechCase(
    id: 'c_jobs',
    title: '斯坦福演讲',
    author: '乔布斯',
    scene: '毕业演讲',
    learners: 152000,
    free: false,
    intro: '三个故事串起人生，真诚胜过技巧。',
    excerpt: '人生中的点点滴滴，总有一天会连成一条线，让你变得与众不同。',
    lines: [
      CaseLine(text: '人生中的点点滴滴。',
          highlight: '生活化用词，拉近听众距离', dimIndex: 5, score: 87),
      CaseLine(text: '总有一天会连成一条线。',
          highlight: '具象比喻，让抽象变得可感', dimIndex: 1, score: 90),
      CaseLine(text: '让你变得与众不同。',
          highlight: '落到「你」身上，直击个体', dimIndex: 0, score: 88),
    ],
  ),
  SpeechCase(
    id: 'c_winston',
    title: '热血、汗水与眼泪',
    author: '丘吉尔',
    scene: '战时动员',
    learners: 83300,
    free: false,
    intro: '在绝境中给予信念的动员范本。',
    excerpt: '我能奉献的，唯有热血、辛劳、汗水与眼泪。',
    lines: [
      CaseLine(text: '我能奉献的，唯有。',
          highlight: '排他式承诺，破釜沉舟', dimIndex: 3, score: 90),
      CaseLine(text: '热血、辛劳、汗水与眼泪。',
          highlight: '四词排比叠加，情绪推向高点', dimIndex: 2, score: 92),
    ],
  ),
  SpeechCase(
    id: 'c_gandhi',
    title: '退出印度',
    author: '甘地',
    scene: '民族演说',
    learners: 70100,
    free: false,
    intro: '非暴力不合作，短句即成力量。',
    excerpt: '要么行动，要么死亡。让我们行动起来。',
    lines: [
      CaseLine(text: '要么行动，要么死亡。',
          highlight: '二选一强对比，制造张力', dimIndex: 1, score: 89),
      CaseLine(text: '让我们行动起来。',
          highlight: '号召式短句，推动听众行动', dimIndex: 5, score: 91),
    ],
  ),
  SpeechCase(
    id: 'c_original',
    title: '禾风每日一说·开场范本',
    author: '原创',
    scene: '职场通用',
    learners: 56000,
    free: false,
    intro: '为商用替换版权风险自制的原创开场范本。',
    excerpt: '最好的开场，不是漂亮的空话，而是先让对方记住你是谁。',
    lines: [
      CaseLine(text: '最好的开场，不是漂亮的空话。',
          highlight: '先破后立，反常识开篇', dimIndex: 0, score: 88),
      CaseLine(text: '而是先让对方记住你是谁。',
          highlight: '落到具体的人，建立连接', dimIndex: 5, score: 90),
    ],
  ),
];
