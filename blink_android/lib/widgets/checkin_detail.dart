import 'package:flutter/material.dart';
import '../core/live_api.dart';

Future<void> _replyToCheckin(BuildContext context, Map<String, dynamic> checkin, String viewerId, {String? reaction}) async {
    final friendId = field(checkin, 'userId');
    if (friendId.isEmpty || friendId == viewerId) return;
    final name = field(checkin['user'], 'name', 'friend');
    String? message = reaction;
    if (message == null) {
      final controller = TextEditingController();
      message = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
        title: Text('Reply privately to ' + name),
        content: TextField(
          controller: controller, maxLength: 700, maxLines: 4,
          decoration: const InputDecoration(hintText: 'Write a private message...'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Send reply')),
        ],
      ));
      controller.dispose();
    }
    if (!context.mounted || message == null || message.trim().isEmpty) return;
    try {
      final opened = obj(await LiveApi.call('POST', '/inbox/conversations', {'friendId': friendId}));
      final id = field(opened, 'conversationId');
      if (id.isEmpty) throw const LiveApiError('Could not open the private chat.');
      final content = (reaction == null ? 'Replied to Check-In ' : 'Reacted to Check-In ') +
          field(checkin, 'emoji') + ' ' + field(checkin, 'status') + '\n' + message;
      await LiveApi.call('POST', '/inbox/conversations/' + Uri.encodeComponent(id) +
          '/messages', {'body': content});
      if (context.mounted) liveNotice(context, 'Private reply sent to ' + name);
    } catch (e) {
      if (context.mounted) liveNotice(context, e.toString());
    }
  }

Future<void> showBlinkCheckin(BuildContext context, Map<String, dynamic> checkin, String viewerId) async {
    if (viewerId.isEmpty || field(checkin, 'userId') == viewerId) return;
    await showModalBottomSheet<void>(
      context: context, showDragHandle: true, isScrollControlled: true,
      builder: (ctx) => SafeArea(child: SingleChildScrollView(child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(field(checkin['user'], 'name', 'Blink friend') + "'s Check-In",
            style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 10),
          Text(field(checkin, 'emoji') + '  ' + field(checkin, 'status'),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          if (field(checkin, 'note').isNotEmpty) Padding(
            padding: const EdgeInsets.only(top: 6), child: Text(field(checkin, 'note'))),
          const SizedBox(height: 18),
          Wrap(spacing: 8, children: ['❤️','😂','🔥','🥹','👍'].map((emoji) =>
            ActionChip(label: Text(emoji, style: const TextStyle(fontSize: 22)),
              onPressed: () {
                Navigator.pop(ctx);
                _replyToCheckin(context, checkin, viewerId, reaction: emoji);
              })).toList()),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: () { Navigator.pop(ctx); _replyToCheckin(context, checkin, viewerId); },
            icon: const Icon(Icons.mail_outline_rounded),
            label: const Text('Reply privately in Blink Inbox'),
          )),
        ]),
      ))),
    );
  }

