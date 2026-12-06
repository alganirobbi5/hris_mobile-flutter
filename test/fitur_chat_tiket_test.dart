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
    expect(find.text('Open Tiket HR'), findsNothing);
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

    expect(find.text('Open Tiket HR'), findsOneWidget);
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

  testWidgets('detail riwayat tiket memakai preview lampiran seperti pengumuman', (
    WidgetTester tester,
  ) async {
    final http.Client client = MockClient(
      (http.Request request) async => http.Response('[]', 200),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: HrTicketScreen(
          httpClient: client,
          roleLoader: () async => 'employee',
          ticketLoader: ({required bool allScope}) async => <HrTicket>[
            HrTicket(
              id: 4,
              number: 'TK-4',
              type: 'Surat Keterangan Kerja',
              status: 'pending',
              title: 'Surat kerja',
              reason: 'Butuh surat',
              hrReplyNote: 'Surat siap diambil',
              attachmentUrl:
                  'https://hris.deswaintegragroup.id/HRM/uploads/tiket/foto.png',
              replyFileUrl:
                  'https://hris.deswaintegragroup.id/HRM/uploads/tiket/balasan.pdf',
            ),
          ],
        ),
      ),
    );
    await tungguUI(tester);

    await tester.drag(
      find.byType(ListView),
      const Offset(0, -600),
    );
    await tester.pump();
    final Finder kartu = find.text('TK-4');
    await tester.ensureVisible(kartu);
    await tester.pump();
    await tester.tap(kartu);
    await tungguUI(tester);

    expect(find.text('Detail Riwayat'), findsOneWidget);
    expect(find.text('PROSES'), findsOneWidget);
    expect(find.text('ALASAN PENGAJUAN'), findsOneWidget);
    expect(find.text('BALASAN HR'), findsOneWidget);
    expect(find.text('BALASAN SLT'), findsNothing);
    expect(find.text('Belum dilihat oleh Karyawan'), findsOneWidget);
    expect(find.text('Tanggal Dibutuhkan'), findsNothing);
    expect(find.text('LAMPIRAN'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('LAMPIRAN')).dy,
      greaterThan(tester.getTopLeft(find.text('PROSES')).dy),
    );
    expect(find.byType(LampiranPreview), findsNWidgets(2));
    expect(find.byIcon(Icons.fullscreen_rounded), findsOneWidget);
    expect(find.byIcon(Icons.download_rounded), findsOneWidget);
    expect(find.byIcon(Icons.share_outlined), findsNWidgets(2));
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
    await tester.pumpAndSettle();

    expect(capturedAllScope, isTrue);
    expect(find.text('Tiket Karyawan'), findsOneWidget);
    expect(find.text('+ Buat Tiket Baru'), findsNothing);
  });

  testWidgets('Detail tiket menampilkan pipeline, lampiran, dan chat HR', (
    WidgetTester tester,
  ) async {
    final HrTicket ticket = HrTicket(
      id: 9,
      number: 'TK-9',
      type: 'Slip Gaji',
      reason: 'Mohon slip gaji',
      status: 'in_progress',
      employeeName: 'Razu',
    );
    final HrTicketAttachment attachment = HrTicketAttachment(
      id: 4,
      fileName: 'slip-gaji.pdf',
      url: 'https://example.com/slip-gaji.pdf',
      mime: 'application/pdf',
      uploadedByName: 'HR Dignity',
    );
    final HrTicketDetail detail = HrTicketDetail(
      ticket: ticket,
      messages: <HrTicketMessage>[
        HrTicketMessage(
          id: 1,
          message: 'Sedang kami proses',
          senderName: 'HR Dignity',
          senderRole: 'hr',
          attachment: attachment,
        ),
        HrTicketMessage(
          id: 2,
          message: 'Baik, terima kasih',
          senderName: 'Razu',
          senderRole: 'employee',
        ),
      ],
      attachments: <HrTicketAttachment>[attachment],
    );
    String? updatedStatus;
    String? sentMessage;

    await tester.pumpWidget(
      MaterialApp(
        home: HrTicketDetailScreen(
          ticket: ticket,
          isHr: true,
          pollInterval: null,
          detailLoader: (int id) async => detail,
          statusUpdater: (int id, String status) async {
            updatedStatus = status;
          },
          messageSender: (int id, String message) async {
            sentMessage = message;
            return HrTicketMessage(
              id: 0,
              message: message,
              senderName: 'admin',
              senderRole: 'hr',
            );
          },
          fileUploader: (
            int id,
            String fileName,
            String mime,
            String dataUrl,
          ) async =>
              attachment,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Diajukan'), findsWidgets);
    expect(find.text('Diproses HR'), findsWidgets);
    expect(find.text('File Dilampirkan'), findsWidgets);
    expect(find.text('Selesai'), findsWidgets);
    expect(find.text('Lampirkan File (Attach)'), findsOneWidget);
    expect(find.text('Ubah Pipeline Proses'), findsOneWidget);
    expect(find.text('slip-gaji.pdf'), findsWidgets);
    expect(find.text('HR Dignity'), findsOneWidget);

    final Finder pipelineDropdown =
        find.byType(DropdownButtonFormField<String>);
    await tester.ensureVisible(pipelineDropdown);
    await tester.pumpAndSettle();
    await tester.tap(pipelineDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Selesai').last);
    await tester.pumpAndSettle();
    expect(updatedStatus, 'completed');

    await tester.drag(find.byType(ListView), const Offset(0, -520));
    await tester.pumpAndSettle();
    expect(find.text('Sedang kami proses'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Sudah kami kirim');
    await tester.tap(find.byTooltip('Kirim pesan'));
    await tester.pumpAndSettle();
    expect(sentMessage, 'Sudah kami kirim');
    expect(find.text('Sudah kami kirim'), findsOneWidget);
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
    await tester.pumpAndSettle();

    expect(find.text('Fitur ini dalam pengembangan'), findsOneWidget);
    expect(find.text('This feature is currently under maintenance.'), findsOneWidget);
    expect(find.text('Obrolan Pribadi Rekan Kerja'), findsOneWidget);
    expect(find.text('Chat Rekan Kerja'), findsOneWidget);
    expect(find.text('Budi'), findsOneWidget);

    await tester.tap(find.text('Chat Rekan Kerja'));
    await tester.pumpAndSettle();
    expect(find.text('Chat Rekan Kerja'), findsNWidgets(2));
    await tester.tap(find.text('Budi').last);
    await tester.pumpAndSettle();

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

    expect(find.text('Pesan awal'), findsOneWidget);
    expect(find.text('Budi'), findsWidgets);
    expect(find.text('employee'), findsWidgets);

    await tester.enterText(find.byType(TextField), 'Halo Budi');
    await tester.tap(find.byTooltip('Kirim pesan'));
    await tester.pump();
    await tester.pump();
    expect(sent, 'Halo Budi');
    expect(find.text('Halo Budi'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    await tester.pump();
    expect(find.text('Pesan baru otomatis'), findsOneWidget);
  });
}

Future<String?> _namaLengkap() async => 'Razu Pratama';

Future<String?> _username() async => 'razu';

