// 每日一说 首页 smoke test：验证 5 Tab 主框架 + Demo 首页渲染（免费态）
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ai_speech_master/main.dart';

void main() {
  testWidgets('每日一说 5Tab + Demo首页渲染 smoke test', (WidgetTester tester) async {
    // 放大视口，确保 ListView 懒加载下整页可 build（含视口外的今日金句/锁卡）
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const AISpeechMasterApp());

    // 顶部栏标题
    expect(find.text('每日一说'), findsOneWidget);

    // Hero：每日练嘴·金句素材库
    expect(find.text('每日练嘴 · 金句素材库'), findsOneWidget);

    // 今日案例（取素材库第一条静态兜底案例）
    expect(find.text('今日案例 · 跟名人学表达'), findsOneWidget);
    expect(find.textContaining('我有一个梦想'), findsWidgets);

    // 今日金句（qi-card，文本带「」书名号，用 textContaining）
    expect(find.textContaining('最好的开场，是让人记住你这个人'), findsWidgets);
    expect(find.textContaining('三句话讲清一件事，比长篇大论更有力'), findsWidgets);
    expect(find.textContaining('我说清楚了吗'), findsWidgets);

    // 免费态：会员全库锁卡
    expect(find.text('会员全库：9 篇进阶金句已就位'), findsOneWidget);

    // 身份 pill
    expect(find.text('免费'), findsWidgets);
    expect(find.text('会员'), findsWidgets);

    // 5 Tab 底部导航
    expect(find.text('首页'), findsOneWidget);
    expect(find.text('训练'), findsOneWidget);
    expect(find.text('诊断'), findsOneWidget);
    expect(find.text('成长'), findsOneWidget);
    expect(find.text('我的'), findsOneWidget);

    // 等本地存储的读取超时兜底（800ms）跑完，避免测试结束时残留 Timer
    await tester.pump(const Duration(seconds: 2));
  });
}
