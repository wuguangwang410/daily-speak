// 成长页 + AI 三件套渲染 smoke test
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:ai_speech_master/pages/growth_page.dart';
import 'package:ai_speech_master/pages/ai_tools_page.dart';

void main() {
  // 测试环境无 path_provider：给 Hive 独立临时目录并预开 settings 盒，
  // 避免与其他测试并行时共享 settings.lock 文件冲突。
  setUpAll(() async {
    Hive.init('${Directory.systemTemp.path}${Platform.pathSeparator}hive_growth_test');
    await Hive.openBox<dynamic>('settings');
  });

  testWidgets('成长页渲染 smoke test', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: GrowthPage()));
    await tester.pump();
    // 测试环境无 path_provider 通道：跟读/深度两段归档各等 3s 超时后回落空态。
    await tester.pump(const Duration(seconds: 8));

    // 测试环境无本地存储记录 → 显示空态引导（真实设备有记录时展示统计看板/曲线）
    expect(find.text('还没有跟读评测数据'), findsOneWidget);
  });

  testWidgets('AI 三件套渲染 smoke test', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: AiToolsPage()));

    expect(find.text('AI 辅助工具'), findsOneWidget);
    expect(find.text('文案生成'), findsWidgets);
    expect(find.text('模拟对练'), findsOneWidget);
    expect(find.text('AI 改写'), findsOneWidget);
  });
}
