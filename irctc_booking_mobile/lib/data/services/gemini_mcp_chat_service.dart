import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:irctc_booking_mobile/data/services/mcp_client_service.dart';
import 'package:irctc_booking_mobile/domain/models/irctc_models.dart';

class GeminiMcpChatService {
  GeminiMcpChatService({
    required McpClientService mcpClient,
    http.Client? httpClient,
  })  : _mcpClient = mcpClient,
        _httpClient = httpClient ?? http.Client();

  final McpClientService _mcpClient;
  final http.Client _httpClient;

  String _geminiApiKey = '';
  String _geminiModel = 'gemini-2.5-flash';

  String get geminiApiKey => _geminiApiKey;
  String get geminiModel => _geminiModel;
  bool get hasApiKey => _geminiApiKey.trim().isNotEmpty;

  void configureGemini({String? apiKey, String? model}) {
    if (apiKey != null) {
      _geminiApiKey = apiKey.trim();
    }
    if (model != null && model.trim().isNotEmpty) {
      _geminiModel = model.trim();
    }
  }

  /// Processes a user prompt using Gemini MCP Function Calling (when API key is set)
  /// or the built-in MCP Intent Router (which still executes real MCP JSON-RPC tool calls).
  Future<ChatMessage> sendUserMessage({
    required String userText,
    required List<ChatMessage> history,
    List<PassengerProfile> selectedPassengers = const [],
  }) async {
    if (!_mcpClient.isInitialized) {
      await _mcpClient.initialize();
    }

    if (hasApiKey) {
      try {
        return await _runGeminiWithMcpTools(
          userText: userText,
          history: history,
          selectedPassengers: selectedPassengers,
        );
      } catch (_) {
        // Fallback to local MCP tool router if network/key fails
      }
    }

    return _runSmartMcpIntentAgent(
      userText: userText,
      selectedPassengers: selectedPassengers,
    );
  }

  Future<ChatMessage> _runGeminiWithMcpTools({
    required String userText,
    required List<ChatMessage> history,
    required List<PassengerProfile> selectedPassengers,
  }) async {
    final traces = <McpToolCallTrace>[];
    final attachedTrains = <TrainInfo>[];
    TrainInfo? attachedSchedule;
    BookingDraft? attachedDraft;
    ConfirmedTicket? attachedTicket;
    IrctcAutofillHandoffPayload? attachedHandoff;
    String? journeyDate;
    String selectedQuota = 'GN';

    final mcpTools = _mcpClient.cachedTools;
    final functionDeclarations = mcpTools.map((tool) {
      return {
        'name': tool['name'],
        'description': tool['description'],
        'parameters': tool['inputSchema'],
      };
    }).toList();

    final contents = <Map<String, dynamic>>[];
    for (final msg in history.reversed.take(8).toList().reversed) {
      if (msg.role == ChatRole.system) continue;
      contents.add({
        'role': msg.role == ChatRole.user ? 'user' : 'model',
        'parts': [
          {'text': msg.text},
        ],
      });
    }

    final paxContext = selectedPassengers.isNotEmpty
        ? '\n[Currently selected passengers in UI: ${selectedPassengers.map((p) => '${p.fullName} (${p.age}${p.gender}, Berth: ${p.berthPreference}, Food: ${p.foodPreference})').join('; ')}]'
        : '';

    contents.add({
      'role': 'user',
      'parts': [
        {'text': '$userText$paxContext'},
      ],
    });

    final systemInstruction = {
      'parts': [
        {
          'text':
              'You are IRCTC RailAssist AI, an Indian Railways conversational booking assistant connected to an official-style IRCTC MCP Server. '
              'Always use the provided MCP tools (`search_stations`, `search_trains`, `get_train_schedule`, `check_seat_availability`, `manage_saved_passengers`, `create_booking_draft`, `confirm_ticket_booking`, `get_pnr_status`, `cancel_booking`) to answer queries, search routes, prepare booking drafts with passenger details, and confirm tickets. '
              'Today\'s date is ${_formatDate(DateTime.now())}. Keep responses concise, helpful, and well-structured.',
        }
      ]
    };

    var finalReplyText = '';

    for (var turn = 0; turn < 4; turn++) {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$_geminiModel:generateContent?key=$_geminiApiKey',
      );
      final response = await _httpClient
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'systemInstruction': systemInstruction,
              'contents': contents,
              'tools': [
                {'functionDeclarations': functionDeclarations},
              ],
            }),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('Gemini API HTTP ${response.statusCode}');
      }

      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final candidates = body['candidates'] as List<dynamic>? ?? const [];
      if (candidates.isEmpty) break;

      final content = (candidates.first as Map<String, dynamic>)['content']
              as Map<String, dynamic>? ??
          const {};
      final parts = content['parts'] as List<dynamic>? ?? const [];

      contents.add({
        'role': 'model',
        'parts': parts,
      });

      final functionCalls = <Map<String, dynamic>>[];
      for (final part in parts) {
        if (part is Map<String, dynamic>) {
          if (part['text'] is String) {
            finalReplyText = (part['text'] as String).trim();
          }
          if (part['functionCall'] is Map<String, dynamic>) {
            functionCalls.add(part['functionCall'] as Map<String, dynamic>);
          }
        }
      }

      if (functionCalls.isEmpty) {
        break;
      }

      final responseParts = <Map<String, dynamic>>[];
      for (final call in functionCalls) {
        final toolName = call['name'] as String? ?? '';
        final args =
            (call['args'] as Map<String, dynamic>?) ?? <String, dynamic>{};

        final trace = await _mcpClient.callTool(toolName, args);
        traces.add(trace);

        _extractStructuredAttachments(
          trace: trace,
          attachedTrains: attachedTrains,
          onSchedule: (s) => attachedSchedule = s,
          onDraft: (d) => attachedDraft = d,
          onTicket: (t) => attachedTicket = t,
          onHandoff: (h) => attachedHandoff = h,
          onDateQuota: (d, q) {
            journeyDate = d;
            selectedQuota = q;
          },
        );

        responseParts.add({
          'functionResponse': {
            'name': toolName,
            'response': trace.result,
          },
        });
      }

      contents.add({
        'role': 'user',
        'parts': responseParts,
      });
    }

    return ChatMessage(
      id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
      role: ChatRole.assistant,
      text: finalReplyText.isNotEmpty
          ? finalReplyText
          : 'Here are the updated details from the IRCTC MCP server.',
      timestamp: DateTime.now(),
      toolTraces: traces,
      attachedTrains: attachedTrains,
      attachedSchedule: attachedSchedule,
      attachedDraft: attachedDraft,
      attachedTicket: attachedTicket,
      attachedHandoff: attachedHandoff,
      journeyDate: journeyDate,
      selectedQuota: selectedQuota,
      suggestedReplies: _buildSuggestions(
        attachedTrains: attachedTrains,
        attachedDraft: attachedDraft,
        attachedTicket: attachedTicket,
      ),
    );
  }

  /// Intelligent built-in conversational agent that parses user messages
  /// and executes real MCP tool calls via `McpClientService`.
  Future<ChatMessage> _runSmartMcpIntentAgent({
    required String userText,
    required List<PassengerProfile> selectedPassengers,
  }) async {
    final lower = userText.trim().toLowerCase();
    final traces = <McpToolCallTrace>[];
    final attachedTrains = <TrainInfo>[];
    TrainInfo? attachedSchedule;
    BookingDraft? attachedDraft;
    ConfirmedTicket? attachedTicket;
    IrctcAutofillHandoffPayload? attachedHandoff;
    String? journeyDate;
    String selectedQuota =
        lower.contains('tatkal') || lower.contains(' tq') ? 'TQ' : 'GN';

    // 0. Check if preparing Assisted Real IRCTC Autofill Handoff
    if (lower.contains('autofill') ||
        lower.contains('handoff') ||
        lower.contains('open in irctc') ||
        lower.contains('real irctc') ||
        lower.contains('launch irctc')) {
      final draftMatch = RegExp(r'\b(DRF-\d+)\b', caseSensitive: false)
          .firstMatch(userText);
      final draftId = draftMatch?.group(1)?.toUpperCase() ?? 'LATEST';
      final trace = await _mcpClient.callTool(
        'prepare_irctc_autofill_handoff',
        {'draftId': draftId},
      );
      traces.add(trace);
      _extractStructuredAttachments(
        trace: trace,
        attachedTrains: attachedTrains,
        onSchedule: (s) => attachedSchedule = s,
        onDraft: (d) => attachedDraft = d,
        onTicket: (t) => attachedTicket = t,
        onHandoff: (h) => attachedHandoff = h,
        onDateQuota: (_, _) {},
      );
      return ChatMessage(
        id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
        role: ChatRole.assistant,
        text: attachedHandoff != null
            ? 'Prepared **Assisted Official IRCTC Booking Handoff (${attachedHandoff!.handoffId})** via MCP `prepare_irctc_autofill_handoff`!\n\n'
                'All route fields (`${attachedHandoff!.draft.fromStationCode} → ${attachedHandoff!.draft.toStationCode}`, `${attachedHandoff!.draft.journeyDate}`, `${attachedHandoff!.draft.travelClass}/${attachedHandoff!.draft.quota}`) and **${attachedHandoff!.draft.passengers.length} passenger(s)** are mapped for `irctc.co.in/nget` autofill up to the manual Login, CAPTCHA, and official payment step.'
            : _extractTextFromResult(trace.result),
        timestamp: DateTime.now(),
        toolTraces: traces,
        attachedHandoff: attachedHandoff,
        suggestedReplies: const [
          'Confirm simulated booking via UPI',
          'Search Delhi to Mumbai trains',
        ],
      );
    }

    // 1. Check if confirming an existing draft
    if ((lower.contains('confirm') ||
            lower.contains('pay') ||
            lower.contains('issue ticket') ||
            lower.contains('proceed')) &&
        !lower.contains('search')) {
      final paymentMethod = lower.contains('wallet')
          ? 'IRCTC eWallet'
          : (lower.contains('card') ? 'Debit/Credit Card' : 'UPI (IRCTC iPay)');
      final trace = await _mcpClient.callTool('confirm_ticket_booking', {
        'draftId': 'LATEST',
        'paymentMethod': paymentMethod,
      });
      traces.add(trace);
      _extractStructuredAttachments(
        trace: trace,
        attachedTrains: attachedTrains,
        onSchedule: (s) => attachedSchedule = s,
        onDraft: (d) => attachedDraft = d,
        onTicket: (t) => attachedTicket = t,
        onDateQuota: (_, q) {
          selectedQuota = q;
        },
      );

      final reply = attachedTicket != null
          ? 'Your IRCTC e-Ticket has been **CONFIRMED** via MCP tool `confirm_ticket_booking`!\n\n'
              '- **PNR Number:** `${attachedTicket!.pnrNumber}`\n'
              '- **Train:** ${attachedTicket!.bookingDraft.trainNumber} — ${attachedTicket!.bookingDraft.trainName}\n'
              '- **Route:** ${attachedTicket!.bookingDraft.fromStationCode} → ${attachedTicket!.bookingDraft.toStationCode} (${attachedTicket!.bookingDraft.journeyDate})\n'
              '- **Seats:** ${attachedTicket!.passengerSeats.map((s) => '${s.passenger.fullName} (${s.coach}/${s.berthNumber}/${s.berthCode})').join(', ')}'
          : _extractTextFromResult(trace.result);

      return ChatMessage(
        id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
        role: ChatRole.assistant,
        text: reply,
        timestamp: DateTime.now(),
        toolTraces: traces,
        attachedTicket: attachedTicket,
        suggestedReplies: const [
          'Check PNR status',
          'Search Delhi to Mumbai trains',
          'Show saved passengers',
        ],
      );
    }

    // 2. Check if cancelling a PNR
    if (lower.contains('cancel')) {
      final pnrMatch = RegExp(r'\b(\d{10})\b').firstMatch(userText);
      final pnr = pnrMatch?.group(1) ?? 'LATEST';
      final trace = await _mcpClient.callTool('cancel_booking', {
        'pnrNumber': pnr,
      });
      traces.add(trace);
      _extractStructuredAttachments(
        trace: trace,
        attachedTrains: attachedTrains,
        onSchedule: (s) => attachedSchedule = s,
        onDraft: (d) => attachedDraft = d,
        onTicket: (t) => attachedTicket = t,
        onDateQuota: (_, _) {},
      );
      return ChatMessage(
        id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
        role: ChatRole.assistant,
        text: _extractTextFromResult(trace.result),
        timestamp: DateTime.now(),
        toolTraces: traces,
        attachedTicket: attachedTicket,
        suggestedReplies: const [
          'Search Delhi to Mumbai trains',
          'Search Chennai to Bengaluru trains',
        ],
      );
    }

    // 3. Check if checking PNR status
    if (lower.contains('pnr')) {
      final pnrMatch = RegExp(r'\b(\d{10})\b').firstMatch(userText);
      final pnr = pnrMatch?.group(1) ?? 'LATEST';
      final trace = await _mcpClient.callTool('get_pnr_status', {
        'pnrNumber': pnr,
      });
      traces.add(trace);
      _extractStructuredAttachments(
        trace: trace,
        attachedTrains: attachedTrains,
        onSchedule: (s) => attachedSchedule = s,
        onDraft: (d) => attachedDraft = d,
        onTicket: (t) => attachedTicket = t,
        onDateQuota: (_, _) {},
      );
      return ChatMessage(
        id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
        role: ChatRole.assistant,
        text: _extractTextFromResult(trace.result),
        timestamp: DateTime.now(),
        toolTraces: traces,
        attachedTicket: attachedTicket,
        suggestedReplies: const [
          'Cancel PNR',
          'Search trains from Kochi to Trivandrum',
        ],
      );
    }

    // 4. Check if adding/listing passengers
    if (lower.contains('add passenger') ||
        lower.contains('save passenger') ||
        lower.contains('master list') ||
        lower.contains('saved passenger') ||
        lower.contains('show passenger')) {
      if (lower.contains('add') || lower.contains('save')) {
        final parsedPax = _parseInlinePassengers(userText);
        if (parsedPax.isNotEmpty) {
          for (final pax in parsedPax) {
            final trace = await _mcpClient.callTool(
              'manage_saved_passengers',
              {
                'action': 'add',
                'fullName': pax['fullName'],
                'age': pax['age'],
                'gender': pax['gender'],
                'berthPreference': pax['berthPreference'],
                'foodPreference': pax['foodPreference'],
              },
            );
            traces.add(trace);
          }
          return ChatMessage(
            id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
            role: ChatRole.assistant,
            text:
                'Added ${parsedPax.map((p) => '${p['fullName']} (${p['age']}${p['gender']}, ${p['berthPreference']})').join(', ')} to your IRCTC Master List via MCP `manage_saved_passengers`!',
            timestamp: DateTime.now(),
            toolTraces: traces,
            suggestedReplies: const [
              'Search Delhi to Mumbai trains',
              'Book 12952 in 3A for saved passengers',
            ],
          );
        }
      }

      final trace = await _mcpClient.callTool('manage_saved_passengers', {
        'action': 'list',
      });
      traces.add(trace);
      return ChatMessage(
        id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
        role: ChatRole.assistant,
        text:
            'Here is your IRCTC Master Passenger List retrieved from the MCP Server:\n\n${_extractTextFromResult(trace.result)}\n\nYou can say **"Add passenger Rahul Nair, 29, M, UB, Veg"** or select passengers when drafting a ticket.',
        timestamp: DateTime.now(),
        toolTraces: traces,
        suggestedReplies: const [
          'Add passenger Priya Menon, 26, F, LB, Veg',
          'Book 12952 in 3A for Sivaprasad NK',
        ],
      );
    }

    // 5. Check if viewing train route / schedule
    final trainNoMatch = RegExp(r'\b(\d{5})\b').firstMatch(userText);
    if (trainNoMatch != null &&
        (lower.contains('schedule') ||
            lower.contains('route') ||
            lower.contains('stops') ||
            lower.contains('timetable') ||
            lower.contains('halt'))) {
      final trainNo = trainNoMatch.group(1)!;
      final trace = await _mcpClient.callTool('get_train_schedule', {
        'trainNumber': trainNo,
      });
      traces.add(trace);
      _extractStructuredAttachments(
        trace: trace,
        attachedTrains: attachedTrains,
        onSchedule: (s) => attachedSchedule = s,
        onDraft: (d) => attachedDraft = d,
        onTicket: (t) => attachedTicket = t,
        onDateQuota: (_, _) {},
      );
      return ChatMessage(
        id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
        role: ChatRole.assistant,
        text: attachedSchedule != null
            ? 'Here is the complete station-by-station route schedule for **${attachedSchedule!.trainNumber} — ${attachedSchedule!.trainName}** via MCP `get_train_schedule`:'
            : _extractTextFromResult(trace.result),
        timestamp: DateTime.now(),
        toolTraces: traces,
        attachedSchedule: attachedSchedule,
        suggestedReplies: [
          'Book $trainNo in 3A',
          'Book $trainNo in 2A (Tatkal)',
        ],
      );
    }

    // 6. Check if drafting a booking for a specific train number or "book ..."
    if (lower.contains('book') || lower.contains('draft')) {
      String? targetTrainNo = trainNoMatch?.group(1);

      // If user said "Book Rajdhani from Delhi to Mumbai in 3A" without a 5-digit number, search first!
      if (targetTrainNo == null) {
        final routePair = _extractRouteFromText(userText);
        if (routePair != null) {
          final searchTrace = await _mcpClient.callTool('search_trains', {
            'fromStation': routePair.$1,
            'toStation': routePair.$2,
            'journeyDate': _extractDateFromText(userText),
            'quota': selectedQuota,
          });
          traces.add(searchTrace);
          _extractStructuredAttachments(
            trace: searchTrace,
            attachedTrains: attachedTrains,
            onSchedule: (_) {},
            onDraft: (_) {},
            onTicket: (_) {},
            onDateQuota: (d, q) {
              journeyDate = d;
              selectedQuota = q;
            },
          );
          if (attachedTrains.isNotEmpty) {
            targetTrainNo = attachedTrains.first.trainNumber;
          }
        }
      }

      if (targetTrainNo != null) {
        final travelClass = _extractClassFromText(userText) ?? '3A';
        final dateStr = _extractDateFromText(userText);
        final inlinePassengers = _parseInlinePassengers(userText);

        final passengerPayload = inlinePassengers.isNotEmpty
            ? inlinePassengers
            : (selectedPassengers.isNotEmpty
                ? selectedPassengers.map((p) => p.toJson()).toList()
                : _mcpClient.embeddedEngine.savedPassengers
                    .take(2)
                    .map((p) => p.toJson())
                    .toList());

        final draftTrace = await _mcpClient.callTool('create_booking_draft', {
          'trainNumber': targetTrainNo,
          'journeyDate': dateStr,
          'travelClass': travelClass,
          'quota': selectedQuota,
          'passengers': passengerPayload,
        });
        traces.add(draftTrace);
        _extractStructuredAttachments(
          trace: draftTrace,
          attachedTrains: attachedTrains,
          onSchedule: (s) => attachedSchedule = s,
          onDraft: (d) => attachedDraft = d,
          onTicket: (t) => attachedTicket = t,
          onDateQuota: (_, _) {},
        );

        return ChatMessage(
          id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
          role: ChatRole.assistant,
          text: attachedDraft != null
              ? 'I\'ve prepared your **IRCTC Booking Draft (${attachedDraft!.draftId})** via MCP `create_booking_draft`!\n\n'
                  'Review the passenger manifest, berth preferences, and fare breakdown below, then tap **"Confirm & Pay"** or reply **"Confirm booking"** to generate your PNR.'
              : _extractTextFromResult(draftTrace.result),
          timestamp: DateTime.now(),
          toolTraces: traces,
          attachedDraft: attachedDraft,
          suggestedReplies: [
            'Confirm booking via UPI',
            'Show schedule for $targetTrainNo',
          ],
        );
      }
    }

    // 7. Default / Route Search ("trains from X to Y", or station names)
    final route = _extractRouteFromText(userText) ?? ('NDLS', 'MMCT');
    final dateStr = _extractDateFromText(userText);
    final travelClass = _extractClassFromText(userText) ?? 'ALL';

    final searchTrace = await _mcpClient.callTool('search_trains', {
      'fromStation': route.$1,
      'toStation': route.$2,
      'journeyDate': dateStr,
      'travelClass': travelClass,
      'quota': selectedQuota,
    });
    traces.add(searchTrace);
    _extractStructuredAttachments(
      trace: searchTrace,
      attachedTrains: attachedTrains,
      onSchedule: (s) => attachedSchedule = s,
      onDraft: (d) => attachedDraft = d,
      onTicket: (t) => attachedTicket = t,
      onDateQuota: (d, q) {
        journeyDate = d;
        selectedQuota = q;
      },
    );

    final firstTrainNo =
        attachedTrains.isNotEmpty ? attachedTrains.first.trainNumber : '12952';

    return ChatMessage(
      id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
      role: ChatRole.assistant,
      text: attachedTrains.isNotEmpty
          ? 'Found **${attachedTrains.length} trains** from **${attachedTrains.first.fromStationName} (${attachedTrains.first.fromStationCode})** to **${attachedTrains.first.toStationName} (${attachedTrains.first.toStationCode})** for **$dateStr** ($selectedQuota Quota) via MCP `search_trains`.\n\nTap any class chip on a train card below to draft your booking with your selected passengers, or tell me which train and class you want!'
          : _extractTextFromResult(searchTrace.result),
      timestamp: DateTime.now(),
      toolTraces: traces,
      attachedTrains: attachedTrains,
      journeyDate: journeyDate ?? dateStr,
      selectedQuota: selectedQuota,
      suggestedReplies: [
        'Book $firstTrainNo in 3A',
        'Book $firstTrainNo in 2A (Tatkal)',
        'Show schedule for $firstTrainNo',
      ],
    );
  }

  void _extractStructuredAttachments({
    required McpToolCallTrace trace,
    required List<TrainInfo> attachedTrains,
    required void Function(TrainInfo) onSchedule,
    required void Function(BookingDraft) onDraft,
    required void Function(ConfirmedTicket) onTicket,
    void Function(IrctcAutofillHandoffPayload)? onHandoff,
    required void Function(String, String) onDateQuota,
  }) {
    final structured =
        trace.result['structuredContent'] as Map<String, dynamic>? ?? const {};
    final type = structured['type'] as String? ?? '';

    switch (type) {
      case 'train_search_results':
        final rawTrains = structured['trains'] as List<dynamic>? ?? const [];
        final parsed = rawTrains
            .whereType<Map<String, dynamic>>()
            .map(TrainInfo.fromJson)
            .toList();
        attachedTrains
          ..clear()
          ..addAll(parsed);
        final jDate =
            structured['journeyDate'] as String? ?? _formatDate(DateTime.now());
        final quota = structured['quota'] as String? ?? 'GN';
        onDateQuota(jDate, quota);
        break;

      case 'train_schedule':
        final rawTrain = structured['train'] as Map<String, dynamic>?;
        if (rawTrain != null) {
          onSchedule(TrainInfo.fromJson(rawTrain));
        }
        break;

      case 'booking_draft':
        final rawDraft = structured['draft'] as Map<String, dynamic>?;
        if (rawDraft != null) {
          onDraft(BookingDraft.fromJson(rawDraft));
        }
        break;

      case 'confirmed_ticket':
      case 'pnr_status':
      case 'cancelled_ticket':
        final rawTicket = structured['ticket'] as Map<String, dynamic>?;
        if (rawTicket != null) {
          onTicket(ConfirmedTicket.fromJson(rawTicket));
        }
        break;

      case 'irctc_autofill_handoff':
        final rawHandoff = structured['handoff'] as Map<String, dynamic>?;
        if (rawHandoff != null && onHandoff != null) {
          onHandoff(IrctcAutofillHandoffPayload.fromJson(rawHandoff));
        }
        break;
    }
  }

  (String, String)? _extractRouteFromText(String text) {
    final fromToRegex = RegExp(
      r'(?:from\s+)?([a-zA-Z\s]{3,20}?)\s+(?:to|->|-|towards)\s+([a-zA-Z]{3,20})',
      caseSensitive: false,
    );
    final match = fromToRegex.firstMatch(text);
    if (match != null) {
      final rawFrom = match
          .group(1)!
          .replaceAll(
            RegExp(
              r'\b(search|find|show|trains|train|book|tickets|ticket|between|from)\b',
              caseSensitive: false,
            ),
            '',
          )
          .trim();
      final rawTo = match.group(2)!.trim();
      if (rawFrom.isNotEmpty && rawTo.isNotEmpty) {
        return (rawFrom, rawTo);
      }
    }

    // Look for known city names in order of appearance
    const knownCities = [
      'delhi',
      'mumbai',
      'chennai',
      'bengaluru',
      'bangalore',
      'kolkata',
      'howrah',
      'kochi',
      'ernakulam',
      'trivandrum',
      'thiruvananthapuram',
      'kozhikode',
      'calicut',
      'hyderabad',
      'secunderabad',
      'ahmedabad',
      'pune',
      'varanasi',
      'jaipur',
      'coimbatore',
      'goa',
      'ndls',
      'mmct',
      'mas',
      'sbc',
      'ers',
      'tvc',
      'hwh',
    ];
    final lower = text.toLowerCase();
    final found = <(int, String)>[];
    for (final city in knownCities) {
      final idx = lower.indexOf(city);
      if (idx != -1) {
        found.add((idx, city));
      }
    }
    found.sort((a, b) => a.$1.compareTo(b.$1));
    if (found.length >= 2) {
      return (found[0].$2, found[1].$2);
    }
    return null;
  }

  String? _extractClassFromText(String text) {
    final upper = text.toUpperCase();
    for (final code in ['1A', '2A', '3A', 'SL', 'EC', 'CC', '2S']) {
      if (RegExp('\\b$code\\b').hasMatch(upper)) return code;
    }
    final lower = text.toLowerCase();
    if (lower.contains('sleeper')) return 'SL';
    if (lower.contains('chair car')) return 'CC';
    if (lower.contains('executive')) return 'EC';
    if (lower.contains('first ac') || lower.contains('1st ac')) return '1A';
    if (lower.contains('second ac') || lower.contains('2nd ac')) return '2A';
    if (lower.contains('third ac') || lower.contains('3rd ac')) return '3A';
    return null;
  }

  String _extractDateFromText(String text) {
    final isoMatch = RegExp(r'\b(20\d{2}-\d{2}-\d{2})\b').firstMatch(text);
    if (isoMatch != null) return isoMatch.group(1)!;
    final lower = text.toLowerCase();
    final now = DateTime.now();
    if (lower.contains('today')) {
      return _formatDate(now);
    }
    if (lower.contains('day after tomorrow')) {
      return _formatDate(now.add(const Duration(days: 2)));
    }
    if (lower.contains('next week')) {
      return _formatDate(now.add(const Duration(days: 7)));
    }
    return _formatDate(now.add(const Duration(days: 1)));
  }

  List<Map<String, dynamic>> _parseInlinePassengers(String text) {
    final results = <Map<String, dynamic>>[];

    // Pattern 1: "Name, 28, M, LB, Veg" or "Name 28M LB"
    final pattern = RegExp(
      r'([A-Z][a-zA-Z]+(?:\s+[A-Z][a-zA-Z]+)?)\s*[,\s]+(\d{1,2})\s*[,\s]*([MFmf])\b(?:\s*[,\s]*(LB|MB|UB|SL|SU|WS|NP))?(?:\s*[,\s]*(Veg|Non-Veg|Jain))?',
    );
    for (final m in pattern.allMatches(text)) {
      final name = m.group(1)!.trim();
      if (['Book', 'Train', 'From', 'Search', 'Add', 'Passenger']
          .contains(name)) {
        continue;
      }
      results.add({
        'fullName': name,
        'age': int.tryParse(m.group(2) ?? '28') ?? 28,
        'gender': (m.group(3) ?? 'M').toUpperCase(),
        'berthPreference': (m.group(4) ?? 'LB').toUpperCase(),
        'foodPreference': m.group(5) ?? 'Veg',
      });
    }

    if (results.isNotEmpty) return results;

    // Pattern 2: Check if user mentioned any saved passenger names
    final lower = text.toLowerCase();
    for (final saved in _mcpClient.embeddedEngine.savedPassengers) {
      if (lower.contains(saved.fullName.toLowerCase()) ||
          lower.contains(saved.fullName.split(' ').first.toLowerCase())) {
        results.add(saved.toJson());
      }
    }
    return results;
  }

  List<String> _buildSuggestions({
    required List<TrainInfo> attachedTrains,
    required BookingDraft? attachedDraft,
    required ConfirmedTicket? attachedTicket,
  }) {
    if (attachedDraft != null) {
      return [
        'Confirm booking via UPI',
        'Show schedule for ${attachedDraft.trainNumber}',
      ];
    }
    if (attachedTicket != null) {
      return [
        'Check PNR ${attachedTicket.pnrNumber}',
        'Search Chennai to Bengaluru trains',
      ];
    }
    if (attachedTrains.isNotEmpty) {
      final t = attachedTrains.first;
      return [
        'Book ${t.trainNumber} in 3A',
        'Book ${t.trainNumber} in 2A (Tatkal)',
        'Show schedule for ${t.trainNumber}',
      ];
    }
    return const [
      'Search Delhi to Mumbai trains',
      'Search Chennai to Bengaluru Vande Bharat',
      'Show saved passengers',
    ];
  }

  String _extractTextFromResult(Map<String, dynamic> result) {
    final content = result['content'] as List<dynamic>? ?? const [];
    for (final item in content) {
      if (item is Map<String, dynamic> && item['text'] is String) {
        return item['text'] as String;
      }
    }
    return 'Completed MCP operation.';
  }

  String _formatDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
