/// 素材卡片组件：分类色块图标 + 标题 + 分类 + 浏览量 + 朗读入口
/// 用于首页素材卡片流。
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/material_item.dart';

class MaterialCard extends StatelessWidget {
  final MaterialItem material;
  final VoidCallback? onTap;

  const MaterialCard({super.key, required this.material, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.large),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              // 分类色块图标
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: _categoryColor(material.category).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppRadius.medium),
                ),
                child: Icon(
                  _categoryIcon(material.category),
                  color: _categoryColor(material.category),
                  size: 28,
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              // 文本区
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      material.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Text(
                          material.category.label,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: AppColors.primary,
                              ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          '${material.readCount} 人读过',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              // 朗读入口
              const Icon(Icons.play_circle_fill, color: AppColors.primary, size: 32),
            ],
          ),
        ),
      ),
    );
  }

  /// 分类对应的主题色（暖色标签体系，对齐 UI 规范 V1）
  static Color _categoryColor(MaterialCategory c) {
    switch (c) {
      case MaterialCategory.life:
        return AppColors.infoBlue; // 蓝·人生感悟
      case MaterialCategory.socialOpen:
        return AppColors.success; // 绿·社交开场
      case MaterialCategory.friends:
        return AppColors.accent; // 金·朋友聚会
      case MaterialCategory.workplace:
        return AppColors.infoBlue; // 蓝·职场发言
      case MaterialCategory.treat:
        return AppColors.primary; // 橙·领导宴请
      case MaterialCategory.education:
        return AppColors.accent; // 金·升学致辞
      case MaterialCategory.wedding:
        return AppColors.primaryDeep; // 橙深·婚礼致辞
    }
  }

  /// 分类对应图标
  static IconData _categoryIcon(MaterialCategory c) {
    switch (c) {
      case MaterialCategory.life:
        return Icons.self_improvement;
      case MaterialCategory.socialOpen:
        return Icons.waving_hand;
      case MaterialCategory.friends:
        return Icons.groups;
      case MaterialCategory.workplace:
        return Icons.work_outline;
      case MaterialCategory.treat:
        return Icons.restaurant;
      case MaterialCategory.education:
        return Icons.school;
      case MaterialCategory.wedding:
        return Icons.favorite;
    }
  }
}
