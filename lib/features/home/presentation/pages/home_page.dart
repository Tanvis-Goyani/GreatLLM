import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/theme_cubit.dart';
import '../../../../core/widgets/glass.dart';
import '../../../../core/widgets/loaders.dart';
import '../../../../core/widgets/motion.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../chat/domain/entities/chat_entities.dart';
import '../../../chat/presentation/bloc/conversation_list_bloc.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _pagingController = PagingController<int, ConversationEntity>(
    firstPageKey: 0,
  );

  @override
  void initState() {
    super.initState();
    _pagingController.addPageRequestListener(_fetchPage);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _applyState(context.read<ConversationListBloc>().state);
    });
  }

  void _fetchPage(int pageKey) {
    context.read<ConversationListBloc>().add(
      ConversationListFetchEvent(page: pageKey),
    );
  }

  void _applyState(ConversationListState state) {
    if (state.status == ConversationListStatus.loaded) {
      final nextKey = state.isLastPage ? null : state.currentPage + 1;
      if (state.currentPage == 0) {
        _pagingController.value = PagingState(
          nextPageKey: nextKey,
          itemList: state.newItems,
          error: null,
        );
      } else if (state.isLastPage) {
        _pagingController.appendLastPage(state.newItems);
      } else {
        _pagingController.appendPage(state.newItems, nextKey!);
      }
    } else if (state.status == ConversationListStatus.error) {
      _pagingController.error = state.errorMessage;
    }
  }

  @override
  void dispose() {
    _pagingController.dispose();
    super.dispose();
  }

  Future<void> _openChat(String? conversationId) async {
    final path = conversationId == null
        ? AppRoutes.chat
        : '${AppRoutes.chat}?id=$conversationId';
    await context.push(path);
    if (mounted) {
      context.read<ConversationListBloc>().add(
        const ConversationListFetchEvent(page: 0),
      );
    }
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return AppStrings.goodMorning;
    if (h < 17) return AppStrings.goodAfternoon;
    return AppStrings.goodEvening;
  }

  String _displayName(AuthState state) {
    final user = state.user;
    if (user == null) return AppStrings.fallbackName;
    final dn = user.displayName?.trim() ?? '';
    if (dn.isNotEmpty) return dn.split(' ').first;
    return user.email.split('@').first;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        title: Text(AppStrings.appName, style: AppTypography.brand(c.textPrimary)),
        actions: [
          BlocBuilder<ThemeCubit, ThemeMode>(
            builder: (context, mode) => IconButton(
              tooltip: 'Theme',
              icon: Icon(_themeIcon(mode)),
              onPressed: () => context.read<ThemeCubit>().cycle(),
            ),
          ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () =>
                context.read<AuthBloc>().add(const AuthSignOutEvent()),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: AuroraBackground()),
          BlocListener<ConversationListBloc, ConversationListState>(
            listener: (context, state) => _applyState(state),
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FadeSlideIn(
                          child: Text(
                            '${_greeting()},',
                            style: AppTypography.body(c.textSecondary),
                          ),
                        ),
                        const SizedBox(height: 2),
                        FadeSlideIn(
                          delay: AppMotion.fast,
                          child: BlocBuilder<AuthBloc, AuthState>(
                            builder: (context, authState) => Text(
                              _displayName(authState),
                              style: AppTypography.displayLarge(c.textPrimary),
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        FadeSlideIn(
                          delay: const Duration(milliseconds: 140),
                          child: _NewChatCard(onTap: () => _openChat(null)),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                    child: Text(
                      AppStrings.recents,
                      style: AppTypography.overline(c.textTertiary),
                    ),
                  ),
                ),
                PagedSliverList<int, ConversationEntity>(
                  pagingController: _pagingController,
                  builderDelegate:
                      PagedChildBuilderDelegate<ConversationEntity>(
                        itemBuilder: (context, conversation, index) =>
                            _ConversationTile(
                              conversation: conversation,
                              onTap: () => _openChat(conversation.id),
                            ),
                        firstPageProgressIndicatorBuilder: (_) =>
                            const ConversationListSkeleton(),
                        noItemsFoundIndicatorBuilder: (_) =>
                            const _EmptyRecents(),
                      ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData _themeIcon(ThemeMode mode) => switch (mode) {
    ThemeMode.system => Icons.brightness_auto_rounded,
    ThemeMode.light => Icons.light_mode_rounded,
    ThemeMode.dark => Icons.dark_mode_rounded,
  };
}

class _NewChatCard extends StatelessWidget {
  final VoidCallback onTap;
  const _NewChatCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.accent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: Row(
            children: [
              Icon(Icons.add_rounded, color: c.onAccent, size: 22),
              const SizedBox(width: 12),
              Text(
                AppStrings.newChat,
                style: AppTypography.bodyStrong(c.onAccent),
              ),
              const Spacer(),
              Icon(
                Icons.arrow_forward_rounded,
                color: c.onAccent.withValues(alpha: 0.7),
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  final ConversationEntity conversation;
  final VoidCallback onTap;
  const _ConversationTile({required this.conversation, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: c.surfaceAlt,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: c.textSecondary,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        conversation.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyStrong(c.textPrimary),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _formatDate(conversation.updatedAt),
                        style: AppTypography.caption(c.textTertiary),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: c.textTertiary,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${(diff.inDays / 7).floor()}w ago';
  }
}

class _EmptyRecents extends StatelessWidget {
  const _EmptyRecents();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 40, 20, 20),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.forum_outlined, color: c.textTertiary, size: 40),
            const SizedBox(height: 14),
            Text(
              AppStrings.noConversations,
              style: AppTypography.bodyStrong(c.textSecondary),
            ),
            const SizedBox(height: 4),
            Text(
              AppStrings.startNewChatHint,
              style: AppTypography.caption(c.textTertiary),
            ),
          ],
        ),
      ),
    );
  }
}
