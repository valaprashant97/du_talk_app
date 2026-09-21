import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/home_controller.dart';
import '../../core/app_colors.dart';
import '../../core/app_spacing.dart';
import '../../models/chat_session_item.dart';

/// Displays recent chat history in the desktop sidebar with ChatGPT-style minimalist UI.
class ChatHistorySection extends StatelessWidget {
  final bool isCollapsed;

  const ChatHistorySection({
    super.key,
    required this.isCollapsed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final controller = HomeController.to;

    final headerColor =
        isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final iconColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    if (isCollapsed) {
      return Obx(() {
        final chats = controller.recentChats;

        return Column(
          children: [
            // "+" quick action button when collapsed
            Tooltip(
              message: 'New Practice Session',
              preferBelow: false,
              verticalOffset: 20,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: IconButton(
                  icon: Icon(
                    Icons.add_rounded,
                    size: 20,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                  onPressed: controller.startNewSession,
                  splashRadius: 18,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                ),
              ),
            ),
            const SizedBox(height: 6),
            // Compact recent chat icons with tooltips
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                itemCount: chats.length,
                itemBuilder: (context, index) {
                  final chat = chats[index];
                  final isActive = controller.activeChatId.value == chat.id;

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Tooltip(
                      message: chat.title,
                      preferBelow: false,
                      verticalOffset: 20,
                      child: InkWell(
                        onTap: () => controller.selectChat(chat.id),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          height: 36,
                          decoration: BoxDecoration(
                            color: isActive
                                ? (isDark
                                    ? AppColors.darkActiveItemBg
                                    : AppColors.lightActiveItemBg)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Center(
                            child: Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 16,
                              color: isActive
                                  ? (isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.lightTextPrimary)
                                  : iconColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      });
    }

    // --- EXPANDED SIDEBAR VIEW (ChatGPT Minimalist Style) ---
    return Obx(() {
      final chats = controller.recentChats;
      final activeId = controller.activeChatId.value;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Section Header: "RECENT CHATS" + "+" Button on right
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 10, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'RECENT CHATS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: headerColor,
                  ),
                ),
                Tooltip(
                  message: 'New Practice Session',
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: InkWell(
                      onTap: controller.startNewSession,
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.all(4.0),
                        child: Icon(
                          Icons.add_rounded,
                          size: 18,
                          color: headerColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Scrollable list of chats (ChatGPT style)
          Expanded(
            child: chats.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        'No recent chats',
                        style: TextStyle(
                          fontSize: 12,
                          color: headerColor,
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    itemCount: chats.length,
                    itemBuilder: (context, index) {
                      final chat = chats[index];
                      final isActive = activeId == chat.id;

                      return _ChatSessionTile(
                        chat: chat,
                        isActive: isActive,
                        isDark: isDark,
                        onTap: () => controller.selectChat(chat.id),
                        onRename: (newTitle) =>
                            controller.renameChat(chat.id, newTitle),
                        onDelete: () => controller.deleteChat(chat.id),
                      );
                    },
                  ),
          ),
        ],
      );
    });
  }
}

class _ChatSessionTile extends StatefulWidget {
  final ChatSessionItem chat;
  final bool isActive;
  final bool isDark;
  final VoidCallback onTap;
  final ValueChanged<String> onRename;
  final VoidCallback onDelete;

  const _ChatSessionTile({
    required this.chat,
    required this.isActive,
    required this.isDark,
    required this.onTap,
    required this.onRename,
    required this.onDelete,
  });

  @override
  State<_ChatSessionTile> createState() => _ChatSessionTileState();
}

class _ChatSessionTileState extends State<_ChatSessionTile> {
  bool _isHovered = false;

  void _showRenameDialog(BuildContext context) {
    final textController = TextEditingController(text: widget.chat.title);
    final isDark = widget.isDark;

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor:
              isDark ? AppColors.darkSurface : AppColors.lightSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            side: BorderSide(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          title: Text(
            'Rename Chat',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
          content: TextField(
            controller: textController,
            autofocus: true,
            style: TextStyle(
              fontSize: 13.5,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
            decoration: InputDecoration(
              hintText: 'Enter session title',
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              filled: true,
              fillColor: isDark ? AppColors.darkCard : AppColors.lightCard,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                borderSide: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                borderSide: const BorderSide(
                  color: AppColors.primary,
                  width: 1.5,
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                final text = textController.text.trim();
                if (text.isNotEmpty) {
                  widget.onRename(text);
                }
                Navigator.of(ctx).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    isDark ? const Color(0xFF222736) : AppColors.primary,
                foregroundColor:
                    isDark ? AppColors.darkTextPrimary : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  side: BorderSide(
                    color: isDark
                        ? const Color(0xFF333B50)
                        : const Color(0xFF384054),
                  ),
                ),
                elevation: 0,
              ),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;

    // ChatGPT-style subtle background fills
    final activeBg =
        isDark ? const Color(0xFF222736) : const Color(0xFFE2E8F0);
    final hoverBg =
        isDark ? const Color(0xFF191D28) : const Color(0xFFF1F5F9);

    final titleColor = widget.isActive
        ? (isDark ? Colors.white : const Color(0xFF0F172A))
        : (_isHovered
            ? (isDark ? Colors.white : const Color(0xFF0F172A))
            : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155)));

    final actionIconColor =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 36,
          margin: const EdgeInsets.symmetric(vertical: 1.0),
          padding: const EdgeInsets.only(left: 12, right: 6),
          decoration: BoxDecoration(
            color: widget.isActive
                ? activeBg
                : (_isHovered ? hoverBg : Colors.transparent),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              // Clean ChatGPT-style text title
              Expanded(
                child: Text(
                  widget.chat.title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        widget.isActive ? FontWeight.w600 : FontWeight.w400,
                    color: titleColor,
                    letterSpacing: -0.1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),

              // 3-dot options menu visible on hover or active (ChatGPT style)
              if (_isHovered || widget.isActive)
                PopupMenuButton<String>(
                  icon: Icon(
                    Icons.more_horiz_rounded,
                    size: 16,
                    color: actionIconColor,
                  ),
                  tooltip: 'Options',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.lightBorder,
                    ),
                  ),
                  color: isDark
                      ? AppColors.darkSurface
                      : AppColors.lightSurface,
                  elevation: 6,
                  onSelected: (action) {
                    if (action == 'rename') {
                      _showRenameDialog(context);
                    } else if (action == 'delete') {
                      widget.onDelete();
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem<String>(
                      value: 'rename',
                      height: 36,
                      child: Row(
                        children: [
                          Icon(
                            Icons.edit_outlined,
                            size: 15,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Rename',
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete',
                      height: 36,
                      child: Row(
                        children: const [
                          Icon(
                            Icons.delete_outline_rounded,
                            size: 15,
                            color: AppColors.error,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Delete',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
