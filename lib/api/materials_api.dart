/// ⚠️ 已废弃（2026-11-20）：本文件属于旧的第二套轮询/接口链路，当前唯一在用链路是
/// `lib/services/evaluation_service.dart`。保留仅作历史参考，新页面不要引用；后续迭代可直接删除。
/// 素材库接口：拉取素材列表/详情（MVP 阶段可先走静态数据，接口已预留）
library;

import '../models/material_item.dart';
import 'api_client.dart';

class MaterialsApi {
  /// 获取素材列表，可按分类过滤
  static Future<List<MaterialItem>> fetchMaterials({String? category}) async {
    final res = await ApiClient.dio.get(
      '/materials',
      queryParameters: category == null ? null : {'category': category},
    );
    final data = ApiClient.decode(res) as List;
    return data
        .map((e) => MaterialItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// 获取素材详情
  static Future<MaterialItem> fetchMaterialDetail(String id) async {
    final res = await ApiClient.dio.get('/materials/$id');
    return MaterialItem.fromJson(ApiClient.decode(res) as Map<String, dynamic>);
  }
}
