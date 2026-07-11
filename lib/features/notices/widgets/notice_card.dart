import 'package:flutter/material.dart';
import '../../../backend/services/notice_service.dart';
import '../models/notice_state.dart';
import '../screens/notice_detail_screen.dart';
import '../../../backend/services/bookmark_service.dart';
import 'package:flutter/services.dart';
import 'notice_reaction_bar.dart';

class NoticeCard extends StatelessWidget {
  final NoticeItem notice;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onApprove;
  final VoidCallback? onToggleVisibility;
  final bool isAdmin;
  final bool isSuperUser;

  const NoticeCard({
    super.key,
    required this.notice,
    this.onEdit,
    this.onDelete,
    this.onApprove,
    this.onToggleVisibility,
    this.isAdmin = false,
    this.isSuperUser = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const defaultColor = Colors.blue;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 16 * (1.0 - value)),
          child: Opacity(
            opacity: value,
            child: child,
          ),
        );
      },
      child: Card(
        margin: const EdgeInsets.only(bottom: 8),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colors.outline.withOpacity(0.1)),
        ),
        child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => NoticeDetailScreen(notice: notice)),
        ),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 50,
                  height: 50,
                  color: defaultColor.withOpacity(0.1),
                  child: notice.imagePath != null && notice.imagePath!.isNotEmpty && notice.imagePath!.startsWith('http')
                      ? Image.network(notice.imagePath!, fit: BoxFit.cover, 
                          errorBuilder: (_, __, ___) => const Icon(Icons.notifications, color: defaultColor, size: 20))
                      : const Icon(Icons.notifications, color: defaultColor, size: 20),
                ),
              ),
              const SizedBox(width: 12),
              
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              if (notice.isPinned)
                                const Padding(
                                  padding: EdgeInsets.only(right: 6),
                                  child: Icon(Icons.push_pin, size: 14, color: Colors.blue),
                                ),
                              Expanded(
                                child: Text(
                                  notice.title,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.calendar_today_outlined, size: 10, color: colors.onSurface.withOpacity(0.4)),
                        const SizedBox(width: 4),
                        Text(
                          notice.date,
                          style: TextStyle(color: colors.onSurface.withOpacity(0.4), fontSize: 11),
                        ),
                        const Spacer(),
                        ValueListenableBuilder<Set<String>>(
                          valueListenable: BookmarkService.bookmarkedNoticeIds,
                          builder: (context, bookmarkedIds, _) {
                            final isBookmarked = bookmarkedIds.contains(notice.id);
                            return IconButton(
                              icon: Icon(
                                isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                                size: 18,
                                color: isBookmarked ? colors.primary : colors.onSurface.withOpacity(0.4),
                              ),
                              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              onPressed: () {
                                HapticFeedback.lightImpact();
                                BookmarkService.toggleNoticeBookmark(notice.id, isBookmarked);
                              },
                            );
                          },
                        ),
                        if (notice.tags.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: defaultColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              notice.tags.first,
                              style: const TextStyle(color: defaultColor, fontSize: 9, fontWeight: FontWeight.bold),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    NoticeReactionBar(noticeId: notice.id),
                    if (!notice.isApproved || !notice.isVisible)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            if (!notice.isApproved)
                              _buildBadge('PENDING', Colors.red),
                            if (!notice.isVisible)
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: _buildBadge('HIDDEN', Colors.orange),
                              ),
                          ],
                        ),
                      ),
                    if (isAdmin) ...[
                      const Divider(height: 16, thickness: 0.5),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Admin Actions',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: colors.onSurface.withOpacity(0.4),
                                letterSpacing: 0.5,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildAdminMenu(context),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }

  Widget _buildBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
      child: Text(text, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildAdminMenu(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!notice.isApproved && isSuperUser) ...[
          IconButton(
            icon: const Icon(Icons.check_circle, color: Colors.green, size: 20),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            tooltip: 'Approve Notice',
            onPressed: () {
              onApprove?.call();
              _showToast(context, 'Notice approved successfully!', isError: false);
            },
          ),
          const SizedBox(width: 8),
        ],
        if (isSuperUser) ...[
          IconButton(
            icon: Icon(notice.isPinned ? Icons.push_pin : Icons.push_pin_outlined, color: Colors.blue, size: 20),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            tooltip: notice.isPinned ? 'Unpin Notice' : 'Pin Notice',
            onPressed: () async {
              try {
                await NoticeService.toggleNoticePin(notice.id, !notice.isPinned);
                if (context.mounted) {
                  _showToast(context, notice.isPinned ? 'Notice unpinned!' : 'Notice pinned!', isError: false);
                }
              } catch (e) {
                if (context.mounted) _showToast(context, 'Error: $e', isError: true);
              }
            },
          ),
          const SizedBox(width: 8),
        ],
        IconButton(
          icon: Icon(notice.isVisible ? Icons.visibility : Icons.visibility_off, color: Colors.orange, size: 20),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          tooltip: notice.isVisible ? 'Hide Notice' : 'Show Notice',
          onPressed: () {
            onToggleVisibility?.call();
            _showToast(context, notice.isVisible ? 'Notice hidden!' : 'Notice is now visible!', isError: false);
          },
        ),
        const SizedBox(width: 8),
        IconButton(
          icon: const Icon(Icons.edit_outlined, color: Colors.blueAccent, size: 20),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          tooltip: 'Edit Notice',
          onPressed: onEdit,
        ),
        const SizedBox(width: 8),
        IconButton(
          icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          tooltip: 'Delete Notice',
          onPressed: () {
            onDelete?.call();
            _showToast(context, 'Notice deleted successfully!', isError: false);
          },
        ),
      ],
    );
  }

  void _showToast(BuildContext context, String message, {required bool isError}) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(isError ? Icons.error_outline : Icons.check_circle_outline, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(message, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
          ],
        ),
        backgroundColor: isError ? Colors.redAccent : Colors.teal,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 2),
      ),
    );
  }
}
