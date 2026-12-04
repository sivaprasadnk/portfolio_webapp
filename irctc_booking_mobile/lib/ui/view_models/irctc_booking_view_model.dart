import 'package:flutter/foundation.dart';
import 'package:irctc_booking_mobile/data/services/gemini_mcp_chat_service.dart';
import 'package:irctc_booking_mobile/data/services/mcp_client_service.dart';
import 'package:irctc_booking_mobile/domain/models/irctc_models.dart';

class IrctcBookingViewModel extends ChangeNotifier {
  IrctcBookingViewModel({
    McpClientService? mcpClient,
    GeminiMcpChatService? chatService,
  }) : _mcpClient = mcpClient ?? McpClientService() {
    _chatService =
        chatService ?? GeminiMcpChatService(mcpClient: _mcpClient);
    _selectedPassengerIds.addAll(
      _mcpClient.embeddedEngine.savedPassengers.take(2).map((p) => p.id),
    );
    _seedWelcomeMessage();
  }

  final McpClientService _mcpClient;
  late final GeminiMcpChatService _chatService;

  bool _isDarkMode = true;
  bool _isBusy = false;
  String _selectedFromCode = 'NDLS';
  String _selectedToCode = 'MMCT';
  String _selectedQuota = 'GN';
  String _selectedDate = _tomorrowIso();
  final Set<String> _selectedPassengerIds = {};
  final List<ChatMessage> _messages = [];

  McpClientService get mcpClient => _mcpClient;
  GeminiMcpChatService get chatService => _chatService;
  bool get isDarkMode => _isDarkMode;
  bool get isBusy => _isBusy;
  String get selectedFromCode => _selectedFromCode;
  String get selectedToCode => _selectedToCode;
  String get selectedQuota => _selectedQuota;
  String get selectedDate => _selectedDate;
  List<ChatMessage> get messages => List.unmodifiable(_messages);

  List<RailwayStation> get stations => _mcpClient.embeddedEngine.stations;
  List<PassengerProfile> get savedPassengers =>
      _mcpClient.embeddedEngine.savedPassengers;
  List<ConfirmedTicket> get bookedTickets =>
      _mcpClient.embeddedEngine.bookedTickets;
  Set<String> get selectedPassengerIds =>
      Set.unmodifiable(_selectedPassengerIds);

  List<PassengerProfile> get selectedPassengers => savedPassengers
      .where((p) => _selectedPassengerIds.contains(p.id))
      .toList();

  Future<void> initializeMcp() async {
    if (!_mcpClient.isInitialized) {
      await _mcpClient.initialize();
      notifyListeners();
    }
  }

  void toggleTheme() {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
  }

  void setQuickRoute({
    String? fromCode,
    String? toCode,
    String? quota,
    String? date,
  }) {
    if (fromCode != null) _selectedFromCode = fromCode;
    if (toCode != null) _selectedToCode = toCode;
    if (quota != null) _selectedQuota = quota;
    if (date != null) _selectedDate = date;
    notifyListeners();
  }

  void swapStations() {
    final tmp = _selectedFromCode;
    _selectedFromCode = _selectedToCode;
    _selectedToCode = tmp;
    notifyListeners();
  }

  void togglePassengerSelection(String passengerId) {
    if (_selectedPassengerIds.contains(passengerId)) {
      if (_selectedPassengerIds.length > 1) {
        _selectedPassengerIds.remove(passengerId);
      }
    } else {
      _selectedPassengerIds.add(passengerId);
    }
    notifyListeners();
  }

  Future<void> sendChatMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _isBusy) return;

    final userMsg = ChatMessage(
      id: 'user_${DateTime.now().microsecondsSinceEpoch}',
      role: ChatRole.user,
      text: trimmed,
      timestamp: DateTime.now(),
    );
    _messages.add(userMsg);
    _isBusy = true;
    notifyListeners();

    try {
      final reply = await _chatService.sendUserMessage(
        userText: trimmed,
        history: _messages,
        selectedPassengers: selectedPassengers,
      );
      _messages.add(reply);
    } catch (e) {
      _messages.add(
        ChatMessage(
          id: 'err_${DateTime.now().microsecondsSinceEpoch}',
          role: ChatRole.assistant,
          text: 'Could not complete MCP request: $e',
          timestamp: DateTime.now(),
        ),
      );
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Triggered when the user taps the Quick Search button or a Class Availability chip on a Train Card.
  Future<void> draftBookingFromCard({
    required TrainInfo train,
    required String classCode,
    required String journeyDate,
    required String quota,
  }) async {
    final paxNames = selectedPassengers.isNotEmpty
        ? selectedPassengers
            .map((p) => '${p.fullName} (${p.age}${p.gender}, ${p.berthPreference})')
            .join(' and ')
        : 'Sivaprasad NK (27M, LB)';

    await sendChatMessage(
      'Book ${train.trainNumber} (${train.trainName}) on $journeyDate in $classCode under $quota quota for $paxNames',
    );
  }

  Future<void> confirmDraftBooking(
    BookingDraft draft, {
    String paymentMethod = 'UPI (IRCTC iPay)',
  }) async {
    await sendChatMessage(
      'Confirm booking draft ${draft.draftId} and pay via $paymentMethod',
    );
  }

  Future<void> prepareIrctcAutofillHandoff(BookingDraft draft) async {
    await sendChatMessage(
      'Prepare real IRCTC autofill handoff for draft ${draft.draftId}',
    );
  }

  Future<void> viewTrainSchedule(TrainInfo train) async {
    await sendChatMessage(
      'Show complete route schedule and stops for train ${train.trainNumber}',
    );
  }

  Future<void> addMasterPassenger({
    required String fullName,
    required int age,
    required String gender,
    required String berthPreference,
    required String foodPreference,
  }) async {
    final trace = await _mcpClient.callTool('manage_saved_passengers', {
      'action': 'add',
      'fullName': fullName,
      'age': age,
      'gender': gender,
      'berthPreference': berthPreference,
      'foodPreference': foodPreference,
    });
    final latest = savedPassengers.lastOrNull;
    if (latest != null) {
      _selectedPassengerIds.add(latest.id);
    }
    _messages.add(
      ChatMessage(
        id: 'pax_add_${DateTime.now().microsecondsSinceEpoch}',
        role: ChatRole.assistant,
        text:
            'Added **$fullName** ($age$gender, Berth: $berthPreference, Food: $foodPreference) to your IRCTC Master List via MCP `manage_saved_passengers` and selected them for upcoming bookings.',
        timestamp: DateTime.now(),
        toolTraces: [trace],
      ),
    );
    notifyListeners();
  }

  Future<void> removeMasterPassenger(PassengerProfile passenger) async {
    await _mcpClient.callTool('manage_saved_passengers', {
      'action': 'remove',
      'fullName': passenger.fullName,
    });
    _selectedPassengerIds.remove(passenger.id);
    notifyListeners();
  }

  Future<void> cancelTicketByPnr(String pnr) async {
    await sendChatMessage('Cancel ticket with PNR $pnr');
  }

  void configureMcpAndAi({
    required McpTransportMode transportMode,
    required String remoteUrl,
    required String geminiApiKey,
    required String geminiModel,
  }) {
    _mcpClient.configureTransport(
      mode: transportMode,
      remoteUrl: remoteUrl,
    );
    _chatService.configureGemini(
      apiKey: geminiApiKey,
      model: geminiModel,
    );
    notifyListeners();
  }

  void _seedWelcomeMessage() {
    _messages.add(
      ChatMessage(
        id: 'welcome_0',
        role: ChatRole.assistant,
        text:
            'Namaste! I am **IRCTC RailAssist AI**, connected to the **IRCTC Model Context Protocol (MCP) Server** (`irctc-railassist-mcp`).\n\n'
            'You can chat naturally or use the quick route bar above to:\n'
            '- **Search Trains & Live Availability** (*"Find trains from Delhi to Mumbai tomorrow"*)\n'
            '- **Inspect Route & Halts** (*"Show route schedule for 12952"*)\n'
            '- **Draft Bookings with Passenger Details** (*"Book 12952 in 3A for Sivaprasad NK, 27M LB and Ananya Nair, 25F SL"*)\n'
            '- **Confirm Tickets & Track PNRs** (*"Confirm booking via UPI"*, *"Check PNR status"*)',
        timestamp: DateTime.now(),
        suggestedReplies: const [
          'Find trains from Delhi to Mumbai tomorrow',
          'Search Chennai to Bengaluru Vande Bharat',
          'Search Trivandrum to Kochi trains',
          'Book 12952 in 3A for Sivaprasad NK',
        ],
      ),
    );
  }

  static String _tomorrowIso() {
    final dt = DateTime.now().add(const Duration(days: 1));
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
