import 'package:flutter/material.dart';
import 'package:irctc_booking_mobile/domain/models/irctc_models.dart';
import 'package:irctc_booking_mobile/ui/view_models/irctc_booking_view_model.dart';
import 'package:irctc_booking_mobile/ui/views/widgets/irctc_chat_cards.dart';
import 'package:irctc_booking_mobile/ui/views/widgets/irctc_handoff_card.dart';
import 'package:irctc_booking_mobile/ui/views/widgets/mcp_inspector_dialog.dart';

class IrctcHomeScreen extends StatefulWidget {
  const IrctcHomeScreen({
    super.key,
    required this.viewModel,
  });

  final IrctcBookingViewModel viewModel;

  @override
  State<IrctcHomeScreen> createState() => _IrctcHomeScreenState();
}

class _IrctcHomeScreenState extends State<IrctcHomeScreen> {
  final TextEditingController _chatController = TextEditingController();
  final TextEditingController _pnrLookupController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  int _selectedNavIndex = 0;
  bool _showQuickSearchHeader = true;

  @override
  void initState() {
    super.initState();
    widget.viewModel.initializeMcp();
  }

  @override
  void dispose() {
    _chatController.dispose();
    _pnrLookupController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _submitChat(String text) async {
    if (text.trim().isEmpty) return;
    _chatController.clear();
    _scrollToBottom();
    await widget.viewModel.sendChatMessage(text);
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1D4ED8), Color(0xFFF97316)],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.train_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'IRCTC RailAssist AI',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: Color(0xFF10B981),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          vm.chatService.hasApiKey
                              ? 'MCP Connected • Gemini (${vm.chatService.geminiModel})'
                              : 'MCP Server Active (9 Tools Ready)',
                          style: TextStyle(
                            fontSize: 11,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.7),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Toggle Quick Route Bar',
            onPressed: () {
              setState(() {
                _showQuickSearchHeader = !_showQuickSearchHeader;
              });
            },
            icon: Icon(
              _showQuickSearchHeader
                  ? Icons.expand_less_rounded
                  : Icons.tune_rounded,
            ),
          ),
          IconButton(
            tooltip: 'MCP Server Inspector & Gemini Key',
            onPressed: () {
              showDialog<void>(
                context: context,
                builder: (_) => McpInspectorDialog(viewModel: vm),
              );
            },
            icon: const Icon(Icons.hub_outlined),
          ),
          IconButton(
            tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
            onPressed: vm.toggleTheme,
            icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedNavIndex,
        children: [
          _buildChatAndBookTab(context, vm),
          _buildPassengersTab(context, vm),
          _buildBookingsAndPnrTab(context, vm),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedNavIndex,
        onDestinationSelected: (idx) {
          setState(() => _selectedNavIndex = idx);
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: Icon(Icons.chat_bubble_rounded),
            label: 'Chat & Book',
          ),
          NavigationDestination(
            icon: Badge(
              label: Text('${vm.selectedPassengers.length}'),
              child: const Icon(Icons.group_outlined),
            ),
            selectedIcon: Badge(
              label: Text('${vm.selectedPassengers.length}'),
              child: const Icon(Icons.group),
            ),
            label: 'Passengers',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: vm.bookedTickets.isNotEmpty,
              label: Text('${vm.bookedTickets.length}'),
              child: const Icon(Icons.confirmation_number_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: vm.bookedTickets.isNotEmpty,
              label: Text('${vm.bookedTickets.length}'),
              child: const Icon(Icons.confirmation_number),
            ),
            label: 'PNR & Tickets',
          ),
        ],
      ),
    );
  }

  Widget _buildChatAndBookTab(
    BuildContext context,
    IrctcBookingViewModel vm,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final latestMsg = vm.messages.isNotEmpty ? vm.messages.last : null;

    return Column(
      children: [
        if (_showQuickSearchHeader) _buildQuickRouteAndPassengerBar(context, vm),
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            itemCount: vm.messages.length + (vm.isBusy ? 1 : 0),
            itemBuilder: (context, index) {
              if (index == vm.messages.length) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Calling IRCTC MCP Server tools...',
                        style: TextStyle(fontSize: 13),
                      ),
                    ],
                  ),
                );
              }
              final msg = vm.messages[index];
              return _buildChatMessageItem(context, vm, msg);
            },
          ),
        ),
        if (latestMsg != null && latestMsg.suggestedReplies.isNotEmpty)
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: latestMsg.suggestedReplies.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final suggestion = latestMsg.suggestedReplies[index];
                return ActionChip(
                  avatar: const Icon(Icons.bolt, size: 15),
                  label: Text(
                    suggestion,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onPressed: () => _submitChat(suggestion),
                );
              },
            ),
          ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : Colors.white,
            border: Border(
              top: BorderSide(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Add Passenger to Chat',
                onPressed: () => _showAddPassengerDialog(context, vm),
                icon: const Icon(Icons.person_add_alt_1_outlined),
              ),
              Expanded(
                child: TextField(
                  controller: _chatController,
                  onSubmitted: _submitChat,
                  textInputAction: TextInputAction.send,
                  decoration: InputDecoration(
                    hintText:
                        'Chat to search routes, pick berths, or book (e.g. "Book 12952 in 3A")...',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: vm.isBusy
                    ? null
                    : () => _submitChat(_chatController.text),
                icon: const Icon(Icons.send_rounded, size: 17),
                label: const Text('Send'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuickRouteAndPassengerBar(
    BuildContext context,
    IrctcBookingViewModel vm,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111827) : const Color(0xFFF1F5F9),
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _stationDropdown(
                label: 'From',
                value: vm.selectedFromCode,
                stations: vm.stations,
                onChanged: (val) => vm.setQuickRoute(fromCode: val),
              ),
              IconButton.filledTonal(
                tooltip: 'Swap Origin & Destination',
                onPressed: vm.swapStations,
                icon: const Icon(Icons.swap_horiz, size: 18),
              ),
              _stationDropdown(
                label: 'To',
                value: vm.selectedToCode,
                stations: vm.stations,
                onChanged: (val) => vm.setQuickRoute(toCode: val),
              ),
              DropdownButton<String>(
                value: vm.selectedQuota,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: 'GN', child: Text('General (GN)')),
                  DropdownMenuItem(value: 'TQ', child: Text('Tatkal (TQ)')),
                  DropdownMenuItem(value: 'LD', child: Text('Ladies (LD)')),
                  DropdownMenuItem(value: 'SS', child: Text('Sr. Citizen')),
                ],
                onChanged: (val) => vm.setQuickRoute(quota: val),
              ),
              FilledButton.tonalIcon(
                onPressed: () {
                  _submitChat(
                    'Search trains from ${vm.selectedFromCode} to ${vm.selectedToCode} on ${vm.selectedDate} under ${vm.selectedQuota} quota',
                  );
                },
                icon: const Icon(Icons.search, size: 17),
                label: const Text('Find Trains'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                const Icon(Icons.people_alt_outlined, size: 15),
                const SizedBox(width: 6),
                const Text(
                  'Travellers:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: 8),
                ...vm.savedPassengers.map((p) {
                  final isSelected = vm.selectedPassengerIds.contains(p.id);
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      selected: isSelected,
                      label: Text(
                        '${p.fullName} (${p.age}${p.gender} • ${p.berthPreference})',
                        style: const TextStyle(fontSize: 11),
                      ),
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => vm.togglePassengerSelection(p.id),
                    ),
                  );
                }),
                ActionChip(
                  avatar: const Icon(Icons.add, size: 14),
                  label: const Text(
                    'Add Passenger',
                    style: TextStyle(fontSize: 11),
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _showAddPassengerDialog(context, vm),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stationDropdown({
    required String label,
    required String value,
    required List<RailwayStation> stations,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0xFF3B82F6).withValues(alpha: 0.35),
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isDense: true,
          items: stations.map((s) {
            return DropdownMenuItem(
              value: s.code,
              child: Text(
                '$label: ${s.city} (${s.code})',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildChatMessageItem(
    BuildContext context,
    IrctcBookingViewModel vm,
    ChatMessage msg,
  ) {
    final isUser = msg.role == ChatRole.user;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment:
            isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (msg.toolTraces.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: msg.toolTraces
                    .map((t) => McpToolTracePill(trace: t))
                    .toList(),
              ),
            ),
          Container(
            constraints: const BoxConstraints(maxWidth: 680),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isUser
                  ? const Color(0xFF2563EB)
                  : (isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFF1F5F9)),
              borderRadius: BorderRadius.circular(16),
            ),
            child: SelectableText(
              msg.text,
              style: TextStyle(
                color: isUser
                    ? Colors.white
                    : theme.colorScheme.onSurface,
                fontSize: 14,
                height: 1.4,
              ),
            ),
          ),
          if (msg.attachedTrains.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                children: msg.attachedTrains.map((train) {
                  return TrainSearchResultCard(
                    train: train,
                    journeyDate: msg.journeyDate ?? vm.selectedDate,
                    quota: msg.selectedQuota,
                    onSelectClass: (classCode) {
                      vm.draftBookingFromCard(
                        train: train,
                        classCode: classCode,
                        journeyDate: msg.journeyDate ?? vm.selectedDate,
                        quota: msg.selectedQuota,
                      );
                      _scrollToBottom();
                    },
                    onViewSchedule: () {
                      vm.viewTrainSchedule(train);
                      _scrollToBottom();
                    },
                  );
                }).toList(),
              ),
            ),
          if (msg.attachedSchedule != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: TrainScheduleTimelineCard(train: msg.attachedSchedule!),
            ),
          if (msg.attachedDraft != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: BookingDraftReviewCard(
                draft: msg.attachedDraft!,
                onLaunchIrctcAutofill: () {
                  vm.prepareIrctcAutofillHandoff(msg.attachedDraft!);
                  _scrollToBottom();
                },
                onConfirmAndPay: (method) {
                  vm.confirmDraftBooking(
                    msg.attachedDraft!,
                    paymentMethod: method,
                  );
                  _scrollToBottom();
                },
              ),
            ),
          if (msg.attachedHandoff != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: IrctcAutofillHandoffCard(handoff: msg.attachedHandoff!),
            ),
          if (msg.attachedTicket != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ConfirmedTicketErsCard(
                ticket: msg.attachedTicket!,
                onCheckPnr: () {
                  _submitChat('Check PNR ${msg.attachedTicket!.pnrNumber}');
                },
                onCancelTicket: () {
                  vm.cancelTicketByPnr(msg.attachedTicket!.pnrNumber);
                  _scrollToBottom();
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPassengersTab(
    BuildContext context,
    IrctcBookingViewModel vm,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'IRCTC Master Passenger List',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                Text(
                  'Synced with MCP tool `manage_saved_passengers`. Checked passengers are auto-included when booking.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
            FilledButton.icon(
              onPressed: () => _showAddPassengerDialog(context, vm),
              icon: const Icon(Icons.person_add, size: 17),
              label: const Text('Add Passenger'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ...vm.savedPassengers.map((p) {
          final isSelected = vm.selectedPassengerIds.contains(p.id);
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: CheckboxListTile(
              value: isSelected,
              onChanged: (_) => vm.togglePassengerSelection(p.id),
              secondary: CircleAvatar(
                backgroundColor: const Color(0xFF2563EB),
                child: Text(
                  p.fullName.substring(0, 1).toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              title: Text(
                '${p.fullName} (${p.age} yrs • ${p.gender})',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                'Preferred Berth: ${p.berthPreference} • Food: ${p.foodPreference} • ID: ${p.idCardType}'
                '${p.isSeniorCitizen ? " • Senior Citizen Eligible" : ""}',
              ),
              controlAffinity: ListTileControlAffinity.leading,
            ),
          );
        }),
      ],
    );
  }

  Widget _buildBookingsAndPnrTab(
    BuildContext context,
    IrctcBookingViewModel vm,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Live PNR Status & Booked E-Tickets',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _pnrLookupController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Enter 10-Digit PNR Number',
                  hintText: 'e.g. 4829103742',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.confirmation_number_outlined),
                ),
              ),
            ),
            const SizedBox(width: 10),
            FilledButton.icon(
              onPressed: () {
                final pnr = _pnrLookupController.text.trim().isEmpty
                    ? '4829103742'
                    : _pnrLookupController.text.trim();
                setState(() => _selectedNavIndex = 0);
                _submitChat('Check PNR $pnr');
              },
              icon: const Icon(Icons.search),
              label: const Text('Check via MCP'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (vm.bookedTickets.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                'No tickets booked in this session yet.\nBook a train in the Chat tab or lookup any 10-digit PNR above!',
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          ...vm.bookedTickets.map((ticket) {
            return ConfirmedTicketErsCard(
              ticket: ticket,
              onCheckPnr: () {
                setState(() => _selectedNavIndex = 0);
                _submitChat('Check PNR ${ticket.pnrNumber}');
              },
              onCancelTicket: () => vm.cancelTicketByPnr(ticket.pnrNumber),
            );
          }),
      ],
    );
  }

  void _showAddPassengerDialog(
    BuildContext context,
    IrctcBookingViewModel vm,
  ) {
    final nameCtrl = TextEditingController();
    final ageCtrl = TextEditingController(text: '28');
    String gender = 'M';
    String berth = 'LB';
    String food = 'Veg';

    showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add Passenger to IRCTC Master List'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Full Name (as per Govt ID)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: ageCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Age (Years)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: gender,
                  decoration: const InputDecoration(
                    labelText: 'Gender',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'M', child: Text('Male (M)')),
                    DropdownMenuItem(value: 'F', child: Text('Female (F)')),
                    DropdownMenuItem(
                        value: 'T', child: Text('Transgender (T)')),
                  ],
                  onChanged: (v) => setDialogState(() => gender = v ?? 'M'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: berth,
                  decoration: const InputDecoration(
                    labelText: 'Berth Preference',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'LB', child: Text('Lower (LB)')),
                    DropdownMenuItem(value: 'MB', child: Text('Middle (MB)')),
                    DropdownMenuItem(value: 'UB', child: Text('Upper (UB)')),
                    DropdownMenuItem(
                        value: 'SL', child: Text('Side Lower (SL)')),
                    DropdownMenuItem(
                        value: 'SU', child: Text('Side Upper (SU)')),
                    DropdownMenuItem(
                        value: 'WS', child: Text('Window Side (WS)')),
                    DropdownMenuItem(
                        value: 'NP', child: Text('No Preference (NP)')),
                  ],
                  onChanged: (v) => setDialogState(() => berth = v ?? 'LB'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: food,
                  decoration: const InputDecoration(
                    labelText: 'Catering / Meal Preference',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Veg', child: Text('Vegetarian')),
                    DropdownMenuItem(
                        value: 'Non-Veg', child: Text('Non-Vegetarian')),
                    DropdownMenuItem(value: 'Jain', child: Text('Jain Meal')),
                    DropdownMenuItem(value: 'No Food', child: Text('No Food')),
                  ],
                  onChanged: (v) => setDialogState(() => food = v ?? 'Veg'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final age = int.tryParse(ageCtrl.text.trim()) ?? 28;
                vm.addMasterPassenger(
                  fullName: name,
                  age: age,
                  gender: gender,
                  berthPreference: berth,
                  foodPreference: food,
                );
                Navigator.of(context).pop();
              },
              child: const Text('Save via MCP'),
            ),
          ],
        ),
      ),
    );
  }
}
