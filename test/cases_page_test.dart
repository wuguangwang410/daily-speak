// 案例库 + 案例详情渲染 smoke test
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ai_speech_master/pages/cases_page.dart';
import 'package:ai_speech_master/data/case_data.dart';
import 'package:ai_speech_master/pages/case_detail_page.dart';
import 'package:ai_speech_master/models/user_entitlement.dart';
import 'package:ai_speech_master/services/material_service.dart';

void main() {
  setUp(() => MaterialService.remoteEnabled = false);
  tearDown(() => MaterialService.remoteEnabled = true);

  testWidgets('案例库渲染 smoke test', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: CasesPage()));

    expect(find.text('名人口才案例'), findsOneWidget);
    expect(find.text('我有一个梦想'), findsOneWidget);
    expect(find.text('葛底斯堡演讲'), findsOneWidget);
    expect(find.text('免费'), findsWidgets);
  });

  testWidgets('会员可打开付费案例详情', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    AppSession.current = Entitlement.member;
    addTearDown(() => AppSession.current = Entitlement.free);

    await tester.pumpWidget(const MaterialApp(home: CasesPage()));
    await tester.tap(find.text('葛底斯堡演讲'));
    await tester.pumpAndSettle();

    expect(find.byType(CaseDetailPage), findsOneWidget);
  });

  testWidgets('免费态点击付费案例被会员提示拦下', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    AppSession.current = Entitlement.free;

    await tester.pumpWidget(const MaterialApp(home: CasesPage()));
    await tester.tap(find.text('葛底斯堡演讲'));
    await tester.pump();

    expect(find.text('会员专属案例 · 免费用户可学今日免费案例'), findsOneWidget);
    expect(find.byType(CaseDetailPage), findsNothing);
  });

  testWidgets('案例详情逐句解析渲染 smoke test', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(home: CaseDetailPage(caseData: kSpeechCases.first)),
    );

    expect(find.text('我有一个梦想'), findsWidgets);
    expect(find.text('精读片段'), findsOneWidget);
    expect(find.text('逐句六维解析'), findsOneWidget);
    expect(find.text('跟读评测'), findsOneWidget);
  });
}
