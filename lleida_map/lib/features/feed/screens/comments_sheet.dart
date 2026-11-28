import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../l10n_labels.dart';
import '../models/post.dart';
import '../state/feed_controller.dart';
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
      if (mounted) setState(() => _comments = [...list]);
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    await widget.controller.addComment(widget.post, body);
    final list = await widget.controller.comments(widget.post);
    if (!mounted) return;
    _text.clear();
    setState(() {
      _comments = [...list];
      _sending = false;
    });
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
                            return ListTile(
                              leading: UserAvatar(user: c.author, radius: 16),
                              title: Text.rich(TextSpan(children: [
                                TextSpan(
                                    text: '${c.author.name}  ',
                                    style: const TextStyle(fontWeight: FontWeight.w700)),
                                TextSpan(
                                    text: timeAgo(l, c.createdAt), style: theme.textTheme.bodySmall),
                              ])),
                              subtitle: Text(c.body, style: theme.textTheme.bodyMedium),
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
