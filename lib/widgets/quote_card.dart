/// 金句 / 练嘴稿卡片（对齐 V3.2 首页橙色主题）
/// 组成：三层标签(类型/来源/场景·阶段·能力) + 正文 + why + 主朗读按钮/次级收藏
/// 长文稿支持"展开全文"；免费态未解锁显示锁定引导。
/// 业务字段与回调全部保持原样，不改变收藏、解锁、朗读逻辑。
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/quote.dart';
import 'app_ui.dart';

class QuoteCard extends StatefulWidget {
  final Quote quote;
  final int index;
  final bool locked;
  final bool favorited;
  final bool memorized;
  final VoidCallback? onRead;
  final VoidCallback? onCollect;
  final VoidCallback? onUnlock;

  const QuoteCard({
    super.key,
    required this.quote,
    required this.index,
    this.locked = false,
    this.favorited = false,
    this.memorized = false,
    this.onRead,
    this.onCollect,
    this.onUnlock,
  });

  @override
  State<QuoteCard> createState() => _QuoteCardState();
}

class _QuoteCardState extends State<QuoteCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final q = widget.quote;
    final longText = q.isMaterial;
    return UiCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              UiTag(
                text: longText ? '长文稿' : '金句',
                fg: UiColors.heroDeep,
                bg: UiColors.heroBg,
              ),
              UiTag(
                text: q.isCms ? '团队精选' : 'AI 生成',
                fg: q.isCms ? AppColors.success : AppColors.infoBlue,
                bg: q.isCms ? const Color(0xFFE4F2EA) : const Color(0xFFE7EEF7),
              ),
              UiTag(
                text: [q.scene, q.stage, '练·${q.ability}']
                    .where((s) => s.isNotEmpty)
                    .join(' · '),
                fg: AppColors.textSecondary,
                bg: const Color(0xFFF1F1F4),
              ),
              if (q.structureLabel.isNotEmpty)
                UiTag(text: '框架·${q.structureLabel}', fg: AppColors.primaryDeep, bg: AppColors.primaryLight),
              if (widget.memorized)
                const UiTag(text: '已背 ✓', fg: AppColors.success, bg: Color(0xFFE4F2EA)),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            longText ? q.text : '「${q.text}」',
            maxLines: longText && !_expanded ? 3 : null,
            overflow: longText && !_expanded ? TextOverflow.ellipsis : null,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: AppColors.textPrimary,
            ),
          ),
          if (q.author.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '—— ${q.author}',
              style: const TextStyle(fontSize: 11.5, height: 1.5, color: AppColors.textSecondary),
            ),
          ],
          if (q.painPoint.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '痛点 · ${q.painPoint}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, height: 1.5, color: AppColors.textSecondary),
            ),
          ],
          if (q.goal.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '目标 · ${q.goal}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, height: 1.5, color: AppColors.textSecondary),
            ),
          ],
          if (q.why.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              q.why,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if (longText)
            GestureDetector(
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _expanded ? '收起全文' : '展开全文 ›',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: UiColors.heroDeep,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 11),
          if (widget.locked)
            GestureDetector(
              onTap: widget.onUnlock,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: UiColors.heroBg,
                  border: Border.all(color: UiColors.heroLine),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  '会员解锁 · 点击查看特权 ›',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: UiColors.heroDeep,
                  ),
                ),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 38,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        elevation: 0,
                      ),
                      onPressed: widget.onRead,
                      child: const Text(
                        '开始朗读',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 38,
                  child: OutlinedButton.icon(
                    onPressed: widget.onCollect,
                    icon: Icon(
                      widget.favorited ? Icons.bookmark : Icons.bookmark_border,
                      size: 15,
                    ),
                    label: Text(
                      widget.favorited ? '已收藏' : '收藏',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: UiColors.heroDeep,
                      backgroundColor: UiColors.heroBg,
                      side: BorderSide(color: UiColors.heroLine),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
