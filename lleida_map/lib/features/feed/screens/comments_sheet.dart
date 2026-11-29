import 'package:flutter/material.dart';

import '../../../core/auth/login_prompt.dart';
import '../../../l10n/l10n.dart';
import '../l10n_labels.dart';
import '../models/post.dart';
import '../state/feed_controller.dart';
import '../widgets/ticket_tracker.dart';
import '../widgets/user_avatar.dart';

Future<void> showCommentsSheet(BuildContext context, FeedController controller, Post post) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _CommentsSheet(controller: controller, post: post),
  );
}

class _CommentsSheet extends StatefulWidget {
  const _CommentsSheet({required this.controller, required this.post});

  final FeedController controller;
  final Post post;

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _text = TextEditingController();
  List<Comment>? _comments;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    widget.controller.comments(widget.post).then((list) {
      if (mounted) setState(() => _comments = _pinnedFirst(list));
    });
  }

  static List<Comment> _pinnedFirst(List<Comment> list) =>
      [...list.where((c) => c.pinned), ...list.where((c) => !c.pinned)];

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _sending) return;
    if (!ensureSignedIn(context)) return;
    setState(() => _sending = true);
    try {
      await widget.controller.addComment(widget.post, body);
      final list = await widget.controller.comments(widget.post);
      if (!mounted) return;
      _text.clear();
      setState(() => _comments = _pinnedFirst(list));
    } catch (_) {
      _failed();
    }
    if (mounted) setState(() => _sending = false);
  }

  void _failed() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.actionFailed)));
  }

  Future<void> _edit(Comment comment) async {
    final l = context.l10n;
    final field = TextEditingController(text: comment.body);
    final body = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l.commentEdit),
        content: TextField(
          controller: field,
          autofocus: true,
          minLines: 1,
          maxLines: 5,
          decoration: InputDecoration(hintText: l.commentHint),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(l.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, field.text.trim()),
            child: Text(l.save),
          ),
        ],
      ),
    );
    field.dispose();
    if (body == null || body.isEmpty || body == comment.body) return;
    final Comment updated;
    try {
      updated = await widget.controller.editComment(widget.post, comment, body);
    } catch (_) {
      return _failed();
    }
    if (!mounted) return;
    setState(() => _comments = [for (final c in _comments!) c.id == updated.id ? updated : c]);
  }

  Future<void> _delete(Comment comment) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(l.commentDeleteConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(l.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(dialogContext).colorScheme.error),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l.commentDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.controller.deleteComment(widget.post, comment);
    } catch (_) {
      return _failed();
    }
    if (!mounted) return;
    setState(() => _comments = _comments!.where((c) => c.id != comment.id).toList());
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.commentDeleted)));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final comments = _comments;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.6,
        child: Column(
          children: [
            Text(l.commentsTitle, style: theme.textTheme.titleMedium),
            const Divider(),
            Expanded(
              child: comments == null
                  ? const Center(child: CircularProgressIndicator())
                  : comments.isEmpty
                      ? Center(child: Text(l.noComments))
                      : ListView.builder(
                          itemCount: comments.length,
                          itemBuilder: (_, i) {
                            final c = comments[i];
                            if (c.official) {
                              return Padding(
                                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                                child: OfficialReplyBox(message: c.body, at: c.createdAt, pinned: c.pinned),
                              );
                            }
                            final mine = c.author.id == widget.controller.myId;
                            return ListTile(
                              leading: UserAvatar(user: c.author, radius: 16),
                              title: Text.rich(TextSpan(children: [
                                TextSpan(
                                    text: '${c.author.name}  ',
                                    style: const TextStyle(fontWeight: FontWeight.w700)),
                                TextSpan(
                                    text: timeAgo(l, c.createdAt) + (c.edited ? ' · ${l.commentEdited}' : ''),
                                    style: theme.textTheme.bodySmall),
                              ])),
                              subtitle: Text(c.body, style: theme.textTheme.bodyMedium),
                              trailing: mine
                                  ? PopupMenuButton<bool>(
                                      icon: const Icon(Icons.more_vert, size: 20),
                                      onSelected: (edit) => edit ? _edit(c) : _delete(c),
                                      itemBuilder: (_) => [
                                        PopupMenuItem(
                                          value: true,
                                          child: ListTile(
                                            leading: const Icon(Icons.edit_outlined),
                                            title: Text(l.commentEdit),
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: false,
                                          child: ListTile(
                                            leading:
                                                Icon(Icons.delete_outline, color: theme.colorScheme.error),
                                            title: Text(l.commentDelete,
                                                style: TextStyle(color: theme.colorScheme.error)),
                                          ),
                                        ),
                                      ],
                                    )
                                  : null,
                            );
                          },
                        ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _text,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          hintText: l.commentHint,
                          filled: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                        ),
                      ),
                    ),
                    IconButton.filled(
                      tooltip: l.send,
                      onPressed: _sending ? null : _send,
                      icon: const Icon(Icons.send),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
