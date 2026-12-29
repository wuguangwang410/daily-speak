// 视频评分报告页渲染 smoke test
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ai_speech_master/models/evaluation_result.dart';
import 'package:ai_speech_master/pages/video_report_page.dart';
import 'package:ai_speech_master/pages/diagnosis_page.dart';

void main() {
  testWidgets('视频评分报告页渲染 smoke test', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: VideoReportPage(
          result: const VideoEvaluationResult(
            taskId: 'v1',
            eyeContactScore: 82,
            expressionScore: 78,
            bodyLanguageScore: 80,
            emotionScore: 84,
            overallScore: 81,
            suggestions: ['眼神应更坚定', '手势更开放'],
          ),
        ),
      ),
    );

    expect(find.text('视频体态专项报告'), findsOneWidget);
    expect(find.text('81'), findsOneWidget);
    expect(find.text('眼神交流'), findsOneWidget);
    expect(find.text('表情管理'), findsOneWidget);
    expect(find.text('肢体语言'), findsOneWidget);
    expect(find.text('声画一致性'), findsOneWidget);
  });

  testWidgets('诊断能力罗盘渲染 smoke test', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: DiagnosisPage()));
    await tester.pump();
    // 测试环境无 path_provider 通道，本地归档需等平台调用超时（3s）后回落空态。
    await tester.pump(const Duration(seconds: 4));

    // 空态：免费用户显示会员引导（有报告时展示列表）
    expect(find.text('诊断'), findsWidgets);
    expect(find.text('深度诊断为会员专属能力'), findsOneWidget);
  });
}
