import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/pump.dart';
import 'package:hris_mobile/screens/room_chat_screen.dart';
import 'package:hris_mobile/services/room_chat_service.dart';
import 'package:hris_mobile/models/chat_room.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('history after chat', (tester) async {
    final client = MockClient((r) async => http.Response('[]', 200));
    await tester.pumpWidget(MaterialApp(
      home: RoomChatScreen(
        enabled: true,
        httpClient: client,
        roomLoader: () async => <ChatRoom>[],
        contactLoader: () async => <ChatContact>[ChatContact(employeeId: 5, name: 'Budi', role: 'employee')],
      ),
    ));
    await pumpHinggaTenang(tester);
    await tester.tap(find.text('Chat Rekan Kerja'));
    await pumpHinggaTenang(tester);
    await tester.tap(find.text('Budi').last);
    await pumpHinggaTenang(tester);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.pop();
    await pumpHinggaTenang(tester);
    expect(find.text('Budi'), findsWidgets);
  });
}