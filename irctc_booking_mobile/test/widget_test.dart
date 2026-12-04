import 'package:flutter_test/flutter_test.dart';
import 'package:irctc_booking_mobile/main.dart';
import 'package:irctc_booking_mobile/mcp/irctc_mcp_server_engine.dart';
import 'package:irctc_booking_mobile/ui/view_models/irctc_booking_view_model.dart';

void main() {
  group('IrctcMcpServerEngine JSON-RPC 2.0 tests', () {
    test('handles initialize, tools/list, search_trains, draft & confirm booking',
        () async {
      final engine = IrctcMcpServerEngine();

      final initRes = await engine.handleJsonRpc({
        'jsonrpc': '2.0',
        'id': 1,
        'method': 'initialize',
        'params': {},
      });
      expect(initRes['result']['serverInfo']['name'], 'irctc-railassist-mcp');

      final toolsRes = await engine.handleJsonRpc({
        'jsonrpc': '2.0',
        'id': 2,
        'method': 'tools/list',
        'params': {},
      });
      final tools = toolsRes['result']['tools'] as List<dynamic>;
      expect(tools.length, 10);

      final searchRes = await engine.handleJsonRpc({
        'jsonrpc': '2.0',
        'id': 3,
        'method': 'tools/call',
        'params': {
          'name': 'search_trains',
          'arguments': {
            'fromStation': 'Delhi',
            'toStation': 'Mumbai',
            'journeyDate': '2026-11-20',
            'quota': 'GN',
          },
        },
      });
      final structuredSearch =
          searchRes['result']['structuredContent'] as Map<String, dynamic>;
      expect(structuredSearch['type'], 'train_search_results');
      expect((structuredSearch['trains'] as List).isNotEmpty, isTrue);

      final draftRes = await engine.handleJsonRpc({
        'jsonrpc': '2.0',
        'id': 4,
        'method': 'tools/call',
        'params': {
          'name': 'create_booking_draft',
          'arguments': {
            'trainNumber': '12952',
            'journeyDate': '2026-11-20',
            'travelClass': '3A',
            'quota': 'TQ',
            'passengers': [
              {
                'fullName': 'Sivaprasad NK',
                'age': 27,
                'gender': 'M',
                'berthPreference': 'LB',
              }
            ],
          },
        },
      });
      final draft = draftRes['result']['structuredContent']['draft']
          as Map<String, dynamic>;
      expect(draft['trainNumber'], '12952');
      expect(draft['travelClass'], '3A');

      final confirmRes = await engine.handleJsonRpc({
        'jsonrpc': '2.0',
        'id': 5,
        'method': 'tools/call',
        'params': {
          'name': 'confirm_ticket_booking',
          'arguments': {
            'draftId': draft['draftId'],
            'paymentMethod': 'UPI (IRCTC iPay)',
          },
        },
      });
      final ticket = confirmRes['result']['structuredContent']['ticket']
          as Map<String, dynamic>;
      expect((ticket['pnrNumber'] as String).length, 10);
      expect(ticket['bookingStatus'], 'CONFIRMED');
    });
  });

  testWidgets('IrctcBookingMobileApp renders and processes conversational MCP search',
      (WidgetTester tester) async {
    final vm = IrctcBookingViewModel();
    await tester.pumpWidget(IrctcBookingMobileApp(viewModel: vm));
    await tester.pumpAndSettle();

    expect(find.text('IRCTC RailAssist AI'), findsOneWidget);

    await vm.sendChatMessage('Find trains from Delhi to Mumbai tomorrow');
    await tester.pumpAndSettle();

    expect(find.textContaining('12952'), findsWidgets);
  });
}
