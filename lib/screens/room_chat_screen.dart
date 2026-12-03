import 'package:flutter/material.dart';

import '../widgets/glass_app_bar.dart';

typedef ChatRoomLoader = Future<List<dynamic>> Function();
typedef ChatContactLoader = Future<List<dynamic>> Function();

class RoomChatScreen extends StatelessWidget {
  const RoomChatScreen({
    super.key,
    this.httpClient,
    this.roomLoader,
    this.contactLoader,
  });

  final dynamic httpClient;
  final ChatRoomLoader? roomLoader;
  final ChatContactLoader? contactLoader;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Room Chat')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.construction_rounded,
                size: 64,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                'Fitur ini dalam pengembangan',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'This feature is currently under maintenance.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
