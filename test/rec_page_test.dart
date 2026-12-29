// 音频训练页（sc-rec）渲染 smoke test：验证标题/字体缩放/范文播放条/录音控件
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ai_speech_master/data/quote_data.dart';
import 'package:ai_speech_master/pages/rec_page.dart';

void main() {
  testWidgets('训练页渲染 smoke test', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(home: RecPage(quote: QuoteData.all.first)),
    );

    // 标题
    expect(find.text('朗读训练'), findsOneWidget);

    // 范文播放条
    expect(find.text('AI领读'), findsOneWidget);

    // 字体缩放按钮
    expect(find.text('+'), findsOneWidget);
    expect(find.text('-'), findsOneWidget);

    // 录音控件
    expect(find.text('录音开始'), findsOneWidget);

    // 金句文本
    expect(find.textContaining(QuoteData.all.first.text), findsWidgets);

    // 触发 initState 自动范读的 Future.delayed(350ms)，并让 async 链走完、释放定时器
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
  });
}
