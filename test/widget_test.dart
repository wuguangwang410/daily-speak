// 每日一说 首页 smoke test：验证 5 Tab 主框架 + Demo 首页渲染（免费态）
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:ai_speech_master/main.dart';
import 'package:ai_speech_master/services/material_service.dart';

void main() {
  // 测试环境无 path_provider：给 Hive 独立临时目录并预开 settings 盒，
  // 避免 IndexedStack 内成长页 openBox 卡住；目录与其他测试隔离，并行不撞 lock。
  setUpAll(() async {
    Hive.init('${Directory.systemTemp.path}${Platform.pathSeparator}hive_widget_test');
    await Hive.openBox<dynamic>('settings');
    MaterialService.remoteEnabled = false;
  });

  testWidgets('每日一说 5Tab + Demo首页渲染 smoke test', (WidgetTester tester) async {
    // 放大视口，确保 ListView 懒加载下整页可 build（含视口外的今日金句/锁卡）
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const AISpeechMasterApp());

    // 顶部栏品牌
    expect(find.text('禾风每日一说'), findsOneWidget);

    // 结构卡标签（现行口径）
    expect(find.text('每日练嘴 · 今日结构'), findsOneWidget);

    // 今日案例（取素材库第一条静态兜底案例）
    expect(find.text('今日案例'), findsWidgets);
    expect(find.textContaining('我有一个梦想'), findsWidgets);

    // 今日金句（取本地兜底前三条短金句，文本带「」书名号，用 textContaining）
    final homeQuotes = MaterialService.quotes
        .where((q) => !q.isMaterial)
        .take(3)
        .map((q) => q.text);
    for (final text in homeQuotes) {
      expect(find.textContaining(text), findsWidgets);
    }

    // 免费态：会员全库提示
    expect(find.textContaining('会员全库已就位'), findsOneWidget);

    // 身份 pill
    expect(find.text('免费'), findsWidgets);
    expect(find.text('会员'), findsWidgets);

    // 5 Tab 底部导航
    expect(find.text('首页'), findsOneWidget);
    expect(find.text('训练'), findsOneWidget);
    expect(find.text('诊断'), findsOneWidget);
    expect(find.text('成长'), findsOneWidget);
    expect(find.text('我的'), findsOneWidget);

    // 等本地存储读取超时兜底跑完，避免测试结束残留 Timer
    await tester.pump(const Duration(seconds: 8));
  });
}
