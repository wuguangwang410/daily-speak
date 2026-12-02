// 成长/深度报告模型序列化兼容单测：新字段往返正确；老 JSON 缺字段按默认值兜底，不崩。
import 'package:flutter_test/flutter_test.dart';

import 'package:ai_speech_master/models/deep_report.dart';
import 'package:ai_speech_master/models/growth_record.dart';

void main() {
  test('GrowthRecord 时长字段往返保留；老记录缺字段默认 0', () {
    final r = GrowthRecord(
      materialId: 'q1',
      materialTitle: '测试金句',
      score: 82,
      createdAt: DateTime(2026, 11, 21, 10, 30),
      durationSec: 45,
    );
    final back = GrowthRecord.fromJson(r.toJson());
    expect(back.durationSec, 45);

    // 老数据 JSON：无 durationSec
    final legacy = GrowthRecord.fromJson({
      'materialId': 'q1',
      'materialTitle': '老金句',
      'score': 70,
      'createdAt': '2026-11-20T09:00:00.000',
    });
    expect(legacy.durationSec, 0);
  });

  test('DeepReport kind/时长往返保留；老报告默认 video、时长 0', () {
    final rep = DeepReport(
      id: 'deep_1',
      sceneId: 'interview',
      sceneName: '面试',
      createdAt: DateTime(2026, 11, 21, 11, 0),
      dims: {'语速节奏': 75},
      kind: 'audio',
      durationSec: 60,
    );
    final back = DeepReport.fromJson(rep.toJson());
    expect(back.kind, 'audio');
    expect(back.durationSec, 60);

    // 老数据 JSON：无 kind / durationSec
    final legacy = DeepReport.fromJson({
      'id': 'deep_0',
      'sceneId': 'party',
      'sceneName': '朋友聚会',
      'createdAt': '2026-11-19T08:00:00.000',
      'dims': <String, dynamic>{},
      'items': [],
      'notes': [],
    });
    expect(legacy.kind, 'video');
    expect(legacy.durationSec, 0);
  });
}
