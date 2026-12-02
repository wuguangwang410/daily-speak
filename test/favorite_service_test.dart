// 收藏服务单测：测试环境不初始化 Hive，走纯内存降级路径，验证 toggle 与前缀分库隔离。
import 'package:flutter_test/flutter_test.dart';

import 'package:ai_speech_master/services/favorite_service.dart';

void main() {
  final svc = FavoriteService.instance;

  test('收藏/取消收藏 toggle 状态正确切换', () async {
    const type = FavoriteService.typeQuote;
    const id = 'test_q_toggle';

    expect(svc.isFavorited(type, id), isFalse);

    final first = await svc.toggle(type, id);
    expect(first, isTrue);
    expect(svc.isFavorited(type, id), isTrue);

    final second = await svc.toggle(type, id);
    expect(second, isFalse);
    expect(svc.isFavorited(type, id), isFalse);
  });

  test('quote 与 case 前缀分库互不串', () async {
    await svc.toggle(FavoriteService.typeQuote, 'test_q_iso');
    await svc.toggle(FavoriteService.typeCase, 'test_c_iso');

    expect(svc.isFavorited(FavoriteService.typeQuote, 'test_c_iso'), isFalse);
    expect(svc.isFavorited(FavoriteService.typeCase, 'test_q_iso'), isFalse);

    expect(svc.idsOf(FavoriteService.typeQuote), contains('test_q_iso'));
    expect(svc.idsOf(FavoriteService.typeQuote), isNot(contains('test_c_iso')));
    expect(svc.idsOf(FavoriteService.typeCase), contains('test_c_iso'));
  });

  test('标记已背熟后进入学习库，状态已背且自动收藏', () async {
    const type = FavoriteService.typeQuote;
    const id = 'test_q_mem';

    expect(await svc.setMemorized(type, id, true, title: '标题', text: '正文'), isTrue);
    expect(svc.isMemorized(type, id), isTrue);
    expect(svc.isFavorited(type, id), isTrue);
    expect(svc.entries().any((e) => e.type == type && e.id == id), isTrue);
  });

  test('取消收藏时已背记录保留；取消已背且未收藏则移出学习库', () async {
    const type = FavoriteService.typeCase;
    const id = 'test_c_keep';

    await svc.setMemorized(type, id, true);
    // 取消收藏：已背记录保留，仅清收藏标记
    await svc.toggleFavorite(type, id);
    expect(svc.isMemorized(type, id), isTrue);
    expect(svc.isFavorited(type, id), isFalse);
    expect(svc.entries().any((e) => e.type == type && e.id == id), isTrue);

    // 取消已背：未收藏 → 彻底移出
    await svc.setMemorized(type, id, false);
    expect(svc.entries().any((e) => e.type == type && e.id == id), isFalse);
  });
}
