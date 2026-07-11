import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ShEC_CSE/backend/services/reaction_service.dart';

class NoticeReactionBar extends StatelessWidget {
  final String noticeId;

  const NoticeReactionBar({super.key, required this.noticeId});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Map<String, Map<String, int>>>(
      valueListenable: ReactionService.noticeReactions,
      builder: (context, reactionsMap, _) {
        final noticeReactions = reactionsMap[noticeId] ?? {};
        
        return ValueListenableBuilder<Map<String, String?>>(
          valueListenable: ReactionService.userNoticeReactions,
          builder: (context, userReactionsMap, _) {
            final userReaction = userReactionsMap[noticeId];

            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildReactionButton(context, 'like', '👍', noticeReactions['like'] ?? 0, userReaction == 'like'),
                const SizedBox(width: 8),
                _buildReactionButton(context, 'love', '❤️', noticeReactions['love'] ?? 0, userReaction == 'love'),
                const SizedBox(width: 8),
                _buildReactionButton(context, 'insightful', '💡', noticeReactions['insightful'] ?? 0, userReaction == 'insightful'),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildReactionButton(BuildContext context, String type, String emoji, int count, bool isSelected) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () {
        HapticFeedback.lightImpact();
        ReactionService.toggleReaction(noticeId, type);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? colors.primary.withValues(alpha: 0.15) : colors.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? colors.primary.withValues(alpha: 0.3) : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 14)),
            if (count > 0) ...[
              const SizedBox(width: 4),
              Text(
                count.toString(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? colors.primary : colors.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ]
          ],
        ),
      ),
    );
  }
}
