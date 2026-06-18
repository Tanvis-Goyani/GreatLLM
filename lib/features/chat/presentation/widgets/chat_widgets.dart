import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:go_router/go_router.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/loaders.dart';
import '../../../../injection/injection.dart';
import '../../domain/entities/chat_entities.dart';
import '../bloc/chat_bloc.dart';
import '../bloc/conversation_list_bloc.dart';
import '../bloc/speech_cubit.dart';

// The palette is const per brightness, so the stylesheet only ever has two
// variants. Cache them so streaming (which rebuilds the live row on every token)
// doesn't re-allocate an identical stylesheet each frame.
final Map<Brightness, MarkdownStyleSheet> _mdCache = {};

MarkdownStyleSheet _md(AppPalette c) => _mdCache.putIfAbsent(
  c.brightness,
  () => MarkdownStyleSheet(
    p: AppTypography.body(c.textPrimary).copyWith(height: 1.5),
    strong: AppTypography.bodyStrong(c.textPrimary),
    listBullet: AppTypography.body(c.textPrimary),
    code: TextStyle(
      fontFamily: 'JetBrainsMono',
      color: c.textPrimary,
      fontSize: 13.5,
      backgroundColor: c.surfaceMuted,
    ),
    codeblockDecoration: BoxDecoration(
      color: c.surfaceMuted,
      borderRadius: BorderRadius.circular(12),
    ),
    blockquoteDecoration: BoxDecoration(
      color: c.surfaceAlt,
      borderRadius: BorderRadius.circular(8),
    ),
  ),
);

// ─── MessageBubble ────────────────────────────────────────────────────────────
// User → compact right-aligned bubble. Assistant → bubble-less markdown (Claude
// / Gemini style) so long answers read like a document.

class MessageBubble extends StatelessWidget {
  final MessageEntity message;
  const MessageBubble({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isUser = message.role == MessageRole.user;

    if (isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.fromLTRB(48, 6, 0, 6),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            color: c.userBubble,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(6),
            ),
          ),
          child: Text(message.content, style: AppTypography.body(c.textPrimary)),
        ),
      );
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(0, 8, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MarkdownBody(
            data: message.content.isEmpty ? '…' : message.content,
            styleSheet: _md(c),
          ),
          if (message.isPartial)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                AppStrings.stopped,
                style: AppTypography.caption(c.textTertiary).copyWith(
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          // Action row: speak this response (Groq TTS) + copy to clipboard.
          if (message.content.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SpeakButton(messageId: message.id, text: message.content),
                  CopyButton(text: message.content),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ─── SpeakButton ──────────────────────────────────────────────────────────────
// A speaker affordance under each assistant reply. Idle → speaker icon;
// loading → spinner; playing → animated equalizer (tap again to stop). Rebuilds
// only when THIS message's speech status changes.

class SpeakButton extends StatelessWidget {
  final String messageId;
  final String text;
  const SpeakButton({super.key, required this.messageId, required this.text});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<SpeechCubit, SpeechState>(
      buildWhen: (prev, curr) =>
          prev.statusFor(messageId) != curr.statusFor(messageId),
      builder: (context, state) {
        final status = state.statusFor(messageId);
        return InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () {
            HapticFeedback.selectionClick();
            context.read<SpeechCubit>().toggle(messageId, text);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            child: SizedBox(
              height: 16,
              child: switch (status) {
                SpeechStatus.playing => EqualizerBars(color: c.accent),
                // Honest "working" spinner between the tap and the first audio
                // bytes — the wave only starts once sound is actually playing.
                SpeechStatus.connecting => SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.5,
                    color: c.textTertiary,
                  ),
                ),
                SpeechStatus.idle => Icon(
                  Icons.volume_up_rounded,
                  size: 18,
                  color: c.textTertiary,
                ),
              },
            ),
          ),
        );
      },
    );
  }
}

// ─── CopyButton ───────────────────────────────────────────────────────────────
// Copy-to-clipboard affordance beside the speaker icon. Tapping copies the reply
// and briefly swaps the icon to a checkmark — the confirmation pattern other AI
// apps use. Self-contained: copying is a one-shot platform call, no cubit needed.

class CopyButton extends StatefulWidget {
  final String text;
  const CopyButton({super.key, required this.text});

  @override
  State<CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<CopyButton> {
  bool _copied = false;
  Timer? _resetTimer;

  void _copy() {
    Clipboard.setData(ClipboardData(text: widget.text));
    setState(() => _copied = true);
    _resetTimer?.cancel();
    _resetTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: _copy,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: SizedBox(
          height: 16,
          child: Icon(
            _copied ? Icons.check_rounded : Icons.copy_rounded,
            size: 18,
            color: _copied ? c.accent : c.textTertiary,
            semanticLabel: _copied ? AppStrings.copied : AppStrings.copy,
          ),
        ),
      ),
    );
  }
}

// ─── EqualizerBars ────────────────────────────────────────────────────────────
// Five bars bouncing out of phase while audio plays — the ChatGPT "speaking"
// look. Pure animation, no audio coupling; it shows whenever playback is active.

class EqualizerBars extends StatefulWidget {
  final Color color;
  const EqualizerBars({super.key, required this.color});

  @override
  State<EqualizerBars> createState() => _EqualizerBarsState();
}

class _EqualizerBarsState extends State<EqualizerBars>
    with SingleTickerProviderStateMixin {
  static const int _barCount = 5;
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: List.generate(_barCount, (i) {
            // Offset each bar's phase so they ripple rather than move together.
            final phase = _controller.value * 2 * math.pi + i * 0.9;
            final height = 4 + (math.sin(phase) + 1) / 2 * 12; // 4 → 16
            return Container(
              width: 2.5,
              height: height,
              margin: const EdgeInsets.symmetric(horizontal: 1.3),
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        );
      },
    );
  }
}

// ─── StreamingTextWidget ──────────────────────────────────────────────────────
// Live assistant response: typing dots until the first token, then markdown.

class StreamingTextWidget extends StatelessWidget {
  final String text;
  const StreamingTextWidget({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(0, 8, 24, 8),
      child: text.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: TypingDots(),
            )
          : MarkdownBody(data: text, styleSheet: _md(c)),
    );
  }
}

// ─── ChatInputBar ─────────────────────────────────────────────────────────────

class ChatInputBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isStreaming;
  final bool isLoading;
  final void Function(String message) onSend;
  final VoidCallback onStop;

  const ChatInputBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.isStreaming,
    required this.isLoading,
    required this.onSend,
    required this.onStop,
  });

  void _handleSend() {
    final text = controller.text.trim();
    if (text.isEmpty) return;
    onSend(text);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      color: c.background,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: c.surfaceAlt,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: c.border),
                ),
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  style: AppTypography.body(c.textPrimary),
                  cursorColor: c.accent,
                  minLines: 1,
                  maxLines: 5,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _handleSend(),
                  decoration: InputDecoration(
                    hintText: AppStrings.messageHint,
                    hintStyle: AppTypography.body(c.textTertiary),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 13,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 9),
            _SendStopButton(
              isStreaming: isStreaming,
              isLoading: isLoading,
              onSend: _handleSend,
              onStop: onStop,
            ),
          ],
        ),
      ),
    );
  }
}

class _SendStopButton extends StatelessWidget {
  final bool isStreaming;
  final bool isLoading;
  final VoidCallback onSend;
  final VoidCallback onStop;

  const _SendStopButton({
    required this.isStreaming,
    required this.isLoading,
    required this.onSend,
    required this.onStop,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final showSpinner = isLoading && !isStreaming;
    return GestureDetector(
      onTap: isStreaming ? onStop : (showSpinner ? null : onSend),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 46,
        height: 46,
        decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
        child: showSpinner
            ? Padding(
                padding: const EdgeInsets.all(13),
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(c.onAccent),
                ),
              )
            : Icon(
                isStreaming ? Icons.stop_rounded : Icons.arrow_upward_rounded,
                color: c.onAccent,
                size: 22,
              ),
      ),
    );
  }
}

// ─── ChatDrawer ───────────────────────────────────────────────────────────────

class ChatDrawer extends StatelessWidget {
  const ChatDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Drawer(
      backgroundColor: c.surface,
      width: MediaQuery.of(context).size.width * 0.82,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
      ),
      child: BlocProvider(
        create: (_) => getIt<ConversationListBloc>(),
        child: const _ChatDrawerBody(),
      ),
    );
  }
}

class _ChatDrawerBody extends StatefulWidget {
  const _ChatDrawerBody();

  @override
  State<_ChatDrawerBody> createState() => _ChatDrawerBodyState();
}

class _ChatDrawerBodyState extends State<_ChatDrawerBody> {
  final _pagingController = PagingController<int, ConversationEntity>(
    firstPageKey: 0,
  );

  @override
  void initState() {
    super.initState();
    _pagingController.addPageRequestListener((pageKey) {
      context.read<ConversationListBloc>().add(
        ConversationListFetchEvent(page: pageKey),
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _apply(context.read<ConversationListBloc>().state);
    });
  }

  @override
  void dispose() {
    _pagingController.dispose();
    super.dispose();
  }

  void _apply(ConversationListState state) {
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

  void _newChat() {
    context.read<ChatBloc>().add(const ChatInitEvent());
    Navigator.of(context).pop();
  }

  void _goHome() {
    Navigator.of(context).pop(); // close the drawer
    // `go` (not `pop`) so Home is reached whether or not it's on the stack —
    // the cold-start resume redirect can open chat with no Home beneath it.
    context.go(AppRoutes.home);
  }

  void _open(String id) {
    context.read<ChatBloc>().add(ChatInitEvent(conversationId: id));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      child: BlocListener<ConversationListBloc, ConversationListState>(
        listener: (context, state) => _apply(state),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
              child: Text(
                AppStrings.appName,
                style: AppTypography.brand(c.textPrimary),
              ),
            ),
            _DrawerNavTile(
              icon: Icons.home_rounded,
              label: AppStrings.home,
              onTap: _goHome,
            ),
            const SizedBox(height: 8),
            _DrawerNavTile(
              icon: Icons.add_rounded,
              label: AppStrings.newChat,
              onTap: _newChat,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
              child: Text(
                AppStrings.recents,
                style: AppTypography.overline(c.textTertiary),
              ),
            ),
            Expanded(
              child: PagedListView<int, ConversationEntity>(
                pagingController: _pagingController,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                builderDelegate: PagedChildBuilderDelegate<ConversationEntity>(
                  itemBuilder: (context, conversation, index) => _DrawerTile(
                    title: conversation.title,
                    onTap: () => _open(conversation.id),
                  ),
                  firstPageProgressIndicatorBuilder: (_) =>
                      const ConversationListSkeleton(count: 7),
                  noItemsFoundIndicatorBuilder: (_) => Padding(
                    padding: const EdgeInsets.all(28),
                    child: Center(
                      child: Text(
                        AppStrings.noConversations,
                        style: AppTypography.body(c.textTertiary),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Primary drawer action (Home, New chat): a filled, rounded tile that reads as
// a button — distinct from the lighter recents rows below.
class _DrawerNavTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _DrawerNavTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Material(
        color: c.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Icon(icon, color: c.textPrimary, size: 20),
                const SizedBox(width: 12),
                Text(label, style: AppTypography.bodyStrong(c.textPrimary)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DrawerTile extends StatelessWidget {
  final String title;
  final VoidCallback onTap;
  const _DrawerTile({required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          child: Row(
            children: [
              Icon(
                Icons.chat_bubble_outline_rounded,
                color: c.textTertiary,
                size: 18,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body(c.textPrimary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
