// AI 评测报告页渲染 smoke test：验证综合分/分项/转文字/建议
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ai_speech_master/models/evaluation_result.dart';
import 'package:ai_speech_master/pages/evaluation_report_page.dart';

void main() {
  testWidgets('评测报告页渲染 smoke test', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: EvaluationReportPage(
          result: const AudioEvaluationResult(
            taskId: 't1',
            transcript: '最好的开场，是让人记住你这个人。',
            speechRate: 152,
            toneScore: 84,
            pauseScore: 79,
            misreadScore: 88,
            expressionScore: 76,
            overallScore: 82,
            suggestions: ['开头语速稍快，建议放慢', '停顿偏长，可用短停顿', '重音更明显'],
          ),
        ),
      ),
    );

    expect(find.text('AI 评测报告'), findsOneWidget);
    expect(find.text('朗读综合得分'), findsOneWidget);
    expect(find.text('82'), findsOneWidget);
    expect(find.text('语速'), findsOneWidget);
    expect(find.text('停顿控制'), findsOneWidget);
    expect(find.text('声学感染力'), findsOneWidget);
    expect(find.text('转文字'), findsOneWidget);
    expect(find.text('改进建议'), findsOneWidget);
  });
}
