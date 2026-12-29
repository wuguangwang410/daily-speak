// 金句素材库页（sc-quote）渲染 smoke test：验证标题/场景筛选/三维卡/免费锁定
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ai_speech_master/pages/quote_page.dart';
import 'package:ai_speech_master/services/material_service.dart';

void main() {
  setUp(() => MaterialService.remoteEnabled = false);
  tearDown(() => MaterialService.remoteEnabled = true);

  testWidgets('金句素材库页渲染 smoke test（免费态）', (WidgetTester tester) async {
    // 放大视口，确保懒加载下整页可 build
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: QuotePage()));

    // 标题 + 双供给源标注
    expect(find.text('金句素材库'), findsOneWidget);
    expect(find.textContaining('团队精选'), findsWidgets);

    // 场景筛选 chips
    expect(find.text('全部'), findsWidgets);
    expect(find.text('职场'), findsWidgets);

    // 三维标签卡：免费金句（第一条）可见开始朗读
    expect(find.textContaining(MaterialService.quotes.first.text), findsWidgets);
    expect(find.text('开始朗读'), findsWidgets);

    // 免费态锁定：会员金句显示解锁提示
    expect(find.textContaining('会员解锁'), findsWidgets);
  });
}
