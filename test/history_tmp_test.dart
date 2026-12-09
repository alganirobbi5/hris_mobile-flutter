import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/pump.dart';
import 'package:hris_mobile/screens/chat_detail_screen.dart';
import 'package:hris_mobile/screens/room_chat_screen.dart';
import 'package:hris_mobile/services/room_chat_service.dart';
import 'package:hris_mobile/models/chat_room.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('history after chat', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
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
    await tester.tap(find.byTooltip('Tambah'));
    await pumpHinggaTenang(tester);
    await tester.tap(find.text('Obrolan Baru'));
    await pumpHinggaTenang(tester);
    await tester.tap(find.text('Budi').last);
    await pumpHinggaTenang(tester);
    expect(find.byType(ChatDetailScreen), findsOneWidget);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.pop();
    await pumpHinggaTenang(tester);
    expect(find.byType(RoomChatScreen), findsOneWidget);
  });
}