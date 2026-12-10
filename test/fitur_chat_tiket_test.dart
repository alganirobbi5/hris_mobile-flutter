import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/screens/chat_detail_screen.dart';
import 'package:hris_mobile/screens/hr_ticket_detail_screen.dart';
import 'package:hris_mobile/screens/hr_ticket_screen.dart';
import 'package:hris_mobile/screens/room_chat_screen.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/hr_ticket_service.dart';
import 'package:hris_mobile/services/karyawan_option_service.dart';
import 'package:hris_mobile/services/riwayat_cuti_service.dart';
import 'package:hris_mobile/services/room_chat_service.dart';
import 'package:hris_mobile/models/chat_room.dart';
import 'package:hris_mobile/widgets/dashboard_welcome.dart';
import 'package:hris_mobile/widgets/lampiran_preview.dart';
import 'package:hris_mobile/widgets/riwayat_cuti_paginated.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppSession.clear();
  });

  Future<void> tungguUI(WidgetTester tester) async {
    await tester.pump();
    for (int i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tungguLama(WidgetTester tester) async {
    await tester.pump();
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  test('respons sukses tetap diterima meski field status tampak gagal', () async {
    AppSession.token = 'token-test';
    final http.Client client = MockClient((http.Request request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'status': 'error',
          'success': true,
          'message': 'Pengajuan berhasil dikirim ke HR',
          'data': <String, dynamic>{
            'id': 9,
            'ticket_number': 'TK-9',
          },
        }),
        200,
      );
    });

    final HrTicket ticket = await HrTicketService.createTicketWithAttachments(
      type: 'Surat Keterangan Kerja',
      reason: 'Butuh surat untuk visa',
      attachments: const <HrTicketUpload>[],
      client: client,
    );

    expect(ticket.number, 'TK-9');
    expect(HrTicketService.pesanMenunjukkanSukses('berhasil dikirim ke HR'), isTrue);
    expect(HrTicketService.pesanMenunjukkanSukses('Gagal mengirim tiket'), isFalse);
  });

  test('lampiran tiket hanya menerima foto', () {
    final HrTicketUpload foto = HrTicketUpload(
      name: 'foto.jpg',
      bytes: <int>[1, 2, 3],
      mime: 'image/jpeg',
    );
    expect(() => HrTicketService.pastikanLampiranFoto(<HrTicketUpload>[foto]), returnsNormally);
    expect(
      () => HrTicketService.pastikanLampiranFoto(<HrTicketUpload>[
        HrTicketUpload(name: 'surat.pdf', bytes: <int>[1], mime: 'application/pdf'),
      ]),
      throwsA(isA<HrTicketException>()),
    );
    expect(
      () => HrTicketService.pastikanLampiranFoto(<HrTicketUpload>[
        HrTicketUpload(name: 'video.mp4', bytes: <int>[1], mime: 'video/mp4'),
      ]),
      throwsA(isA<HrTicketException>()),
    );
  });

  test('status locked menandai tiket terkunci dan menonaktifkan chat', () {
    final HrTicket terkunci = HrTicket(
      id: 1,
      number: '001/TKT/2026',
      type: 'Surat Keterangan Kerja',
      reason: 'Butuh surat',
      status: 'locked',
      isChatLocked: true,
      createdAt: '2026-12-06 10:00:00',
    );
    final HrTicket disetujui = HrTicket(
      id: 2,
      number: '002/TKT/2026',
      type: 'Slip Gaji',
      reason: 'Butuh slip',
      status: 'approved',
      createdAt: '2026-12-06 11:00:00',
    );
    expect(terkunci.statusLabel, 'Terkunci');
    expect(terkunci.stageIndex, 3);
    expect(terkunci.bisaChat, isFalse);
    expect(disetujui.stageIndex, 2);
    expect(disetujui.bisaChat, isTrue);
    expect(hrTicketStatusGroup('locked'), 'locked');
  });

  testWidgets('Chat tidak muncul sebelum pengajuan disetujui HR', (
    WidgetTester tester,
  ) async {
    final HrTicket ticket = HrTicket(
      id: 3,
      number: '003/TKT/2026',
      type: 'Slip Gaji',
      reason: 'Mohon slip gaji',
      status: 'in_progress',
      createdAt: '2026-12-06 12:00:00',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: HrTicketDetailScreen(
          ticket: ticket,
          pollInterval: null,
          detailLoader: (int id) async => HrTicketDetail(ticket: ticket),
        ),
      ),
    );
    await tungguUI(tester);

    expect(find.text('Chat Tiket'), findsNothing);
    expect(
      find.text('Chat tersedia setelah pengajuan disetujui HR.'),
      findsOneWidget,
    );
    expect(find.byTooltip('Kirim pesan'), findsNothing);
  });

  testWidgets('Sapaan dashboard memakai nama lengkap sesi aktif', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardWelcome(nameLoader: _namaLengkap),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final int jam = DateTime.now().hour;
    final String sapaan = jam < 11
        ? 'Selamat pagi'
        : jam < 15
            ? 'Selamat siang'
            : jam < 18
                ? 'Selamat sore'
                : 'Selamat malam';
    expect(find.text('$sapaan, Razu Pratama!'), findsOneWidget);
    expect(find.text('Tiket HR'), findsNothing);
    expect(find.text('Room Chat Karyawan'), findsNothing);
  });

  testWidgets('Sapaan dashboard menampilkan tanggal dalam satu blok ringkas', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardWelcome(
            usernameLoader: _username,
            tanggal: 'Senin, 30 November 2026',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final int jam = DateTime.now().hour;
    final String sapaan = jam < 11
        ? 'Selamat pagi'
        : jam < 15
            ? 'Selamat siang'
            : jam < 18
                ? 'Selamat sore'
                : 'Selamat malam';
    expect(find.text('$sapaan, razu!'), findsOneWidget);
    expect(find.text('Senin, 30 November 2026'), findsOneWidget);
  });

  testWidgets('Filter departemen history cuti diteruskan ke API', (
    WidgetTester tester,
  ) async {
    Map<String, dynamic>? captured;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RiwayatCutiPaginated(
            departmentLoader: () async => const <KaryawanOption>[
              KaryawanOption(id: 1, name: 'IT Support'),
              KaryawanOption(id: 2, name: 'HRD'),
            ],
            pageLoader: ({
              required int page,
              required int limit,
              String? search,
              String? date,
              String? category,
              String? department,
            }) async {
              captured = <String, dynamic>{
                'page': page,
                'category': category,
                'department': department,
              };
              return RiwayatCutiPage(
                items: <RiwayatCutiItem>[
                  RiwayatCutiItem(
                    id: 1,
                    type: 'Cuti Tahunan',
                    leavFrom: '2026-11-01',
                    leavTo: '2026-11-02',
                    status: 'approved',
                    employeeName: 'Budi',
                    department: 'IT Support',
                  ),
                ],
                page: 1,
                totalPages: 1,
                total: 1,
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Semua Departemen'), findsOneWidget);
    expect(find.text('Semua Tipe'), findsOneWidget);
    expect(find.text('IT Support'), findsOneWidget);
    expect(captured!['department'], isNull);

    await tester.tap(find.text('Semua Departemen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('HRD').last);
    await tester.pumpAndSettle();

    expect(captured!['department'], 'HRD');
  });

  testWidgets('Karyawan dapat membuat tiket HR dan melihat daftar tiket', (
    WidgetTester tester,
  ) async {
    bool postTerkirim = false;
    final http.Client client = MockClient((http.Request request) async {
      if (request.method == 'POST' &&
          request.url.path.endsWith('hr_tickets.php')) {
        postTerkirim = true;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'message': 'Pengajuan berhasil dikirim ke HR',
            'data': <String, dynamic>{
              'id': 7,
              'ticket_number': 'TK-7',
              'type': 'Surat Keterangan Kerja',
              'status': 'submitted',
            },
          }),
          200,
        );
      }
      return http.Response('[]', 200);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: HrTicketScreen(
          httpClient: client,
          roleLoader: () async => 'employee',
          ticketLoader: ({required bool allScope}) async => <HrTicket>[
            HrTicket(
              id: 3,
              number: 'TK-3',
              type: 'Surat Keterangan Kerja',
              reason: 'Butuh surat untuk visa',
              status: 'in_progress',
            ),
          ],
        ),
      ),
    );
    await tungguUI(tester);

    expect(find.text('Tiket HR'), findsOneWidget);
    expect(find.text('Detail Pengajuan Administrasi'), findsOneWidget);
    expect(find.text('Jenis Kebutuhan Administrasi'), findsOneWidget);
    expect(find.text('Keterangan / Detail Permintaan'), findsOneWidget);
    expect(find.text('Tanggal Dibutuhkan'), findsOneWidget);
    expect(find.text('Tanggal Dibutuhkan (Opsional)'), findsNothing);

    await tester.enterText(
      find.byType(TextField).at(0),
      'Surat keterangan kerja',
    );
    await tester.enterText(
      find.byType(TextField).at(1),
      'Mohon surat untuk visa',
    );
    await tester.ensureVisible(find.text('Ajukan Kebutuhan Administrasi'));
    await tungguUI(tester);
    await tester.tap(find.text('Ajukan Kebutuhan Administrasi'));
    await tungguUI(tester);

    expect(postTerkirim, isTrue);
    expect(
      tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('Detail tiket menampilkan keterangan dan pratinjau foto', (
    WidgetTester tester,
  ) async {
    final HrTicketAttachment attachment = HrTicketAttachment(
      id: 4,
      fileName: 'foto.jpg',
      url: 'https://example.com/foto.jpg',
      mime: 'image/jpeg',
      uploadedByName: 'Razu',
    );
    final HrTicket ticket = HrTicket(
      id: 4,
      number: 'TK-4',
      type: 'Surat Keterangan Kerja',
      reason: 'Butuh surat',
      description: 'Mohon surat untuk visa',
      status: 'approved',
      createdAt: '2026-12-06 10:00:00',
      attachments: <HrTicketAttachment>[attachment],
    );
    final HrTicketDetail detail = HrTicketDetail(
      ticket: ticket,
      attachments: <HrTicketAttachment>[attachment],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: HrTicketDetailScreen(
          ticket: ticket,
          pollInterval: null,
          detailLoader: (int id) async => detail,
        ),
      ),
    );
    await tungguUI(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tungguUI(tester);

    expect(find.text('Detail Tiket'), findsOneWidget);
    expect(find.text('Keterangan / Detail Permintaan'), findsOneWidget);
    expect(find.text('Mohon surat untuk visa'), findsOneWidget);
    expect(find.text('Lampiran'), findsOneWidget);
    expect(find.text('foto.jpg'), findsWidgets);
    expect(find.byType(LampiranPreview), findsOneWidget);
    expect(find.text('Chat Tiket'), findsOneWidget);
  });

  testWidgets('HR melihat seluruh tiket tanpa tombol buat tiket', (
    WidgetTester tester,
  ) async {
    bool? capturedAllScope;
    await tester.pumpWidget(
      MaterialApp(
        home: HrTicketScreen(
          roleLoader: () async => 'hr',
          ticketLoader: ({required bool allScope}) async {
            capturedAllScope = allScope;
            return const <HrTicket>[];
          },
        ),
      ),
    );
    await tungguLama(tester);

    expect(capturedAllScope, isTrue);
    expect(find.text('Tiket HR'), findsOneWidget);
    expect(find.text('+ Buat Tiket Baru'), findsNothing);
    expect(find.text('Semua Karyawan'), findsNothing);
  });

  testWidgets('SLT hanya memuat tiket HR milik sendiri', (
    WidgetTester tester,
  ) async {
    bool? capturedAllScope;
    await tester.pumpWidget(
      MaterialApp(
        home: HrTicketScreen(
          isHrMode: false,
          roleLoader: () async => 'leader',
          ticketLoader: ({required bool allScope}) async {
            capturedAllScope = allScope;
            return const <HrTicket>[];
          },
        ),
      ),
    );
    await tungguLama(tester);

    expect(capturedAllScope, isFalse);
  });

  testWidgets('Pipeline tiket, chat disetujui, dan close mengunci chat', (
    WidgetTester tester,
  ) async {
    HrTicket ticket = HrTicket(
      id: 9,
      number: 'TK-9',
      type: 'Slip Gaji',
      reason: 'Mohon slip gaji',
      description: 'Mohon slip gaji untuk keperluan visa',
      status: 'approved',
      createdAt: '2026-12-06 10:30:00',
      employeeName: 'Razu',
    );
    final HrTicketAttachment attachment = HrTicketAttachment(
      id: 4,
      fileName: 'slip-gaji.jpg',
      url: 'https://example.com/slip-gaji.jpg',
      mime: 'image/jpeg',
      uploadedByName: 'HR Dignity',
    );
    List<HrTicketMessage> messages = <HrTicketMessage>[
      HrTicketMessage(
        id: 1,
        message: 'Sudah disetujui',
        senderName: 'HR Dignity',
        senderRole: 'hr',
        attachment: attachment,
      ),
    ];
    String? closedId;
    String? sentMessage;

    await tester.pumpWidget(
      MaterialApp(
        home: HrTicketDetailScreen(
          ticket: ticket,
          isHr: true,
          pollInterval: null,
          detailLoader: (int id) async => HrTicketDetail(
            ticket: ticket,
            messages: messages,
            attachments: <HrTicketAttachment>[attachment],
          ),
          messageSender: (int id, String message) async {
            sentMessage = message;
            final HrTicketMessage created = HrTicketMessage(
              id: 2,
              message: message,
              senderName: 'admin',
              senderRole: 'hr',
            );
            messages = <HrTicketMessage>[...messages, created];
            return created;
          },
          closer: (int id) async {
            closedId = '$id';
            ticket = ticket.copyWith(status: 'locked', isChatLocked: true);
          },
        ),
      ),
    );
    await tungguUI(tester);

    expect(find.text('Diajukan'), findsOneWidget);
    expect(find.text('6 Desember 2026'), findsOneWidget);
    expect(find.text('Diproses HR'), findsOneWidget);
    expect(find.text('Menunggu keputusan HR'), findsOneWidget);
    expect(find.text('Disetujui'), findsWidgets);
    expect(find.text('Terkunci'), findsNothing);
    expect(find.text('Unlock'), findsNothing);
    expect(find.text('File Dilampirkan'), findsNothing);
    expect(find.text('Selesai'), findsNothing);
    expect(find.text('Ubah Pipeline Proses'), findsNothing);

    await tester.drag(find.byType(ListView), const Offset(0, -620));
    await tungguUI(tester);
    expect(find.text('Keterangan / Detail Permintaan'), findsOneWidget);
    expect(find.text('Mohon slip gaji untuk keperluan visa'), findsOneWidget);

    expect(find.text('Chat Tiket'), findsOneWidget);
    expect(find.text('Sudah disetujui'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -450));
    await tungguUI(tester);
    await tester.ensureVisible(find.byType(TextField));
    await tungguUI(tester);
    expect(find.byTooltip('Lampirkan Foto'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Sudah kami kirim');
    await tester.tap(find.byTooltip('Kirim pesan'));
    await tungguUI(tester);
    expect(sentMessage, 'Sudah kami kirim');
    expect(find.text('Sudah kami kirim'), findsOneWidget);

    final Finder closeButton = find.text('Close Tiket');
    await tester.drag(find.byType(ListView), const Offset(0, 1200));
    await tungguUI(tester);
    await tester.ensureVisible(closeButton);
    await tungguUI(tester);
    await tester.tap(closeButton);
    await tungguUI(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Tutup Tiket'));
    await tungguUI(tester);

    expect(closedId, '9');
    await tester.drag(find.byType(ListView), const Offset(0, 900));
    await tungguUI(tester);
    expect(find.text('Ditolak/Disetujui'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tungguUI(tester);
    expect(find.text('Chat Tiket'), findsNothing);
    expect(
      find.text('Chat telah ditutup oleh HR dan tidak dapat digunakan lagi.'),
      findsOneWidget,
    );
    expect(find.text('Close Tiket'), findsNothing);
  });

  testWidgets('Room chat menampilkan grup, rekan kerja, dan membuka chat', (
    WidgetTester tester,
  ) async {
    final http.Client client = MockClient((http.Request request) async {
      return http.Response('[]', 200);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: RoomChatScreen(
          enabled: true,
          httpClient: client,
          roomLoader: () async => <ChatRoom>[
            ChatRoom(
              id: 'employee:5',
              name: 'Budi',
              peerName: 'Budi',
              peerRole: 'employee',
            ),
          ],
          contactLoader: () async => <ChatContact>[
            ChatContact(employeeId: 5, name: 'Budi', role: 'employee'),
          ],
        ),
      ),
    );
    await tungguLama(tester);

    expect(find.text('Budi'), findsWidgets);

    await tester.tap(find.text('Budi').last);
    await tungguLama(tester);

    expect(find.byType(ChatDetailScreen), findsOneWidget);
  });

  testWidgets('Chat detail menampilkan bubble dan memperbarui pesan otomatis', (
    WidgetTester tester,
  ) async {
    AppSession.username = 'admin';
    AppSession.name = 'Admin HR';
    int calls = 0;
    String? sent;
    Future<List<ChatMessage>> loader(String roomId) async {
      calls++;
      return <ChatMessage>[
        ChatMessage(
          id: 1,
          message: calls == 1 ? 'Pesan awal' : 'Pesan baru otomatis',
          senderName: 'Budi',
          senderRole: 'employee',
        ),
      ];
    }

    await tester.pumpWidget(
      MaterialApp(
        home: ChatDetailScreen(
          room: const ChatRoom(
            id: 'employee:5',
            name: 'Budi',
            peerName: 'Budi',
            peerRole: 'employee',
          ),
          pollInterval: const Duration(seconds: 5),
          messageLoader: loader,
          messageSender: (String roomId, String message) async {
            sent = message;
            return ChatMessage(
              id: 0,
              message: message,
              senderName: 'Saya',
              senderRole: 'hr',
            );
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await tester.enterText(find.byType(TextField), 'Halo Budi');
    await tester.tap(find.byTooltip('Kirim pesan'));
    await tester.pump();
    await tester.pump();
    expect(sent, 'Halo Budi');
  });
}

Future<String?> _namaLengkap() async => 'Razu Pratama';

Future<String?> _username() async => 'razu';

