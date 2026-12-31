import '../../../routes/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/home_controller.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../data/models/chat_session_item.dart';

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
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    if (isCollapsed) {
      return Column(
        children: [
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
          const Spacer(),
        ],
      );
    }

    return Obx(() {
      final chats = controller.recentChats;
      final activeId = controller.activeChatId.value;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 10, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'RECENT CHATS',
                  style: TextStyle(
                    fontSize: 12,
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
                      borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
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
                backgroundColor: isDark
                    ? AppColors.darkActiveItemBg
                    : AppColors.lightActiveItemBg,
                foregroundColor: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  side: BorderSide(
                    color: isDark
                        ? AppColors.darkBorder
                        : AppColors.lightBorderSelected.withValues(alpha: 0.35),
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

    final activeBg =
        isDark ? AppColors.darkActiveItemBg : AppColors.lightActiveItemBg;
    final hoverBg =
        isDark ? AppColors.darkHover : AppColors.lightHover;

    final titleColor = widget.isActive
        ? (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)
        : (_isHovered
            ? (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)
            : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary));

    final actionIconColor =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    final tooltipMessage = widget.chat.duration != Duration.zero
        ? '${widget.chat.title} • ${widget.chat.formattedDuration}'
        : widget.chat.title;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Tooltip(
        message: tooltipMessage,
        waitDuration: const Duration(milliseconds: 600),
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
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
            child: Row(
              children: [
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
              if (_isHovered || widget.isActive)
                PopupMenuButton<String>(
                  icon: Icon(
                    Icons.more_vert_outlined,
                    size: 16,
                    color: actionIconColor,
                  ),
                  tooltip: 'Options',
                  offset: const Offset(0, 32),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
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
                    if (action == 'analytics') {
                      Get.toNamed(
                        AppRoutes.reviewFeedback,
                        arguments: {'session': widget.chat},
                      );
                    } else if (action == 'rename') {
                      _showRenameDialog(context);
                    } else if (action == 'delete') {
                      widget.onDelete();
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem<String>(
                      value: 'analytics',
                      height: 36,
                      child: Row(
                        children: [
                          Icon(
                            Icons.insights_rounded,
                            size: 15,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Session Analytics',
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
    ),
  );
}
}

