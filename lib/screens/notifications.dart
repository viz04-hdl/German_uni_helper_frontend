import 'package:flutter/material.dart';

import '../api/api.dart';
import '../util.dart';
import '../widgets/common.dart';
import 'program_detail.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: RequireLogin(
          what: 'notifications',
          builder: (_) => Loader(
            load: () async => await api.get('/notifications', auth: true) as Map<String, dynamic>,
            builder: (context, data, reload) {
              final items = data['items'] as List;
              Future<void> act(String path) async {
                try {
                  await api.post(path, null, auth: true);
                  await session.refreshUnread();
                  reload();
                } catch (e) {
                  if (context.mounted) showMsg(context, e);
                }
              }

              return ListView(padding: const EdgeInsets.all(16), children: [
                Row(children: [
                  Text('${data['unread']} unread'),
                  const Spacer(),
                  TextButton(
                    onPressed: data['unread'] == 0 ? null : () => act('/notifications/read-all'),
                    child: const Text('Mark all read'),
                  ),
                ]),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No notifications. Deadline reminders for saved programs appear here.'),
                  ),
                for (final n in items)
                  Card(
                    child: ListTile(
                      leading: Icon(n['read_at'] == null
                          ? Icons.mark_email_unread
                          : Icons.drafts_outlined),
                      title: Text('${n['title']}',
                          style: n['read_at'] == null
                              ? const TextStyle(fontWeight: FontWeight.bold)
                              : null),
                      subtitle: Text('${n['body']}\n${'${n['created_at']}'.split('T').first}'),
                      isThreeLine: true,
                      trailing: n['read_at'] == null
                          ? TextButton(
                              onPressed: () => act('/notifications/${n['id']}/read'),
                              child: const Text('Mark read'))
                          : null,
                      onTap: n['program_id'] == null
                          ? null
                          : () {
                              if (n['read_at'] == null) act('/notifications/${n['id']}/read');
                              Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => ProgramDetailScreen(id: n['program_id'])));
                            },
                    ),
                  ),
              ]);
            },
          ),
        ),
      );
}
