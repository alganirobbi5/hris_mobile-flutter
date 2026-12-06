import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/screens/room_chat_screen.dart';

void main() {
  testWidgets('Room Chat tertutup dengan pesan maintenance dan ikon beranimasi', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: RoomChatScreen()));
    await tester.pump();

    expect(find.text('Fitur Sedang Maintenance'), findsOneWidget);
    expect(
      find.textContaining('Room Chat sedang dalam perbaikan'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.build_circle_outlined), findsOneWidget);
    expect(find.byType(ScaleTransition), findsWidgets);
    expect(find.byType(RotationTransition), findsWidgets);
    expect(find.text('Obrolan'), findsNothing);
  });
}
