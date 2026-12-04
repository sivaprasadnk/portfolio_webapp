import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:irctc_booking_mobile/domain/models/irctc_models.dart';

class McpToolTracePill extends StatelessWidget {
  const McpToolTracePill({
    super.key,
    required this.trace,
  });

  final McpToolCallTrace trace;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => _showTraceInspector(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF1E293B)
              : const Color(0xFFEFF6FF),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: trace.isError
                ? Colors.redAccent.withValues(alpha: 0.6)
                : const Color(0xFF3B82F6).withValues(alpha: 0.45),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              trace.isError ? Icons.error_outline : Icons.hub_outlined,
              size: 14,
              color: trace.isError
                  ? Colors.redAccent
                  : const Color(0xFF3B82F6),
            ),
            const SizedBox(width: 6),
            Text(
              'MCP • ${trace.toolName}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '${trace.durationMs}ms',
              style: TextStyle(
                fontSize: 11,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showTraceInspector(BuildContext context) {
    final prettyArgs =
        const JsonEncoder.withIndent('  ').convert(trace.arguments);
    final prettyRes =
        const JsonEncoder.withIndent('  ').convert(trace.result);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.hub, color: Color(0xFF3B82F6)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'MCP Tool Call: ${trace.toolName}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'JSON-RPC tools/call Arguments:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(
                    prettyArgs,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: Color(0xFF86EFAC),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'MCP Server Response:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(
                    prettyRes,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: Color(0xFF93C5FD),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class TrainSearchResultCard extends StatelessWidget {
  const TrainSearchResultCard({
    super.key,
    required this.train,
    required this.journeyDate,
    required this.quota,
    required this.onSelectClass,
    required this.onViewSchedule,
  });

  final TrainInfo train;
  final String journeyDate;
  final String quota;
  final void Function(String classCode) onSelectClass;
  final VoidCallback onViewSchedule;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final badgeColor = switch (train.trainType) {
      'Vande Bharat' => const Color(0xFFF97316),
      'Rajdhani' => const Color(0xFF2563EB),
      'Duronto' => const Color(0xFF7C3AED),
      _ => const Color(0xFF059669),
    };

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111827) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? const Color(0xFF334155)
              : const Color(0xFFE2E8F0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row: Train number, Name, Type badge & Route button
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF1D4ED8),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  train.trainNumber,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  train.trainName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.5)),
                ),
                child: Text(
                  train.trainType,
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Departure -> Duration -> Arrival row
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    train.departureTime,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${train.fromStationCode} • ${train.fromStationName}',
                    style: TextStyle(
                      fontSize: 12,
                      color:
                          theme.colorScheme.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    children: [
                      Text(
                        train.duration,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.circle, size: 7, color: Color(0xFF3B82F6)),
                          Expanded(
                            child: Container(
                              height: 1.5,
                              color: const Color(0xFF3B82F6)
                                  .withValues(alpha: 0.4),
                            ),
                          ),
                          const Icon(
                            Icons.train,
                            size: 15,
                            color: Color(0xFF3B82F6),
                          ),
                          Expanded(
                            child: Container(
                              height: 1.5,
                              color: const Color(0xFF3B82F6)
                                  .withValues(alpha: 0.4),
                            ),
                          ),
                          const Icon(Icons.circle, size: 7, color: Color(0xFF3B82F6)),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Runs: ${train.runningDays.length == 7 ? "Daily" : train.runningDays.join(", ")}',
                        style: TextStyle(
                          fontSize: 10,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    train.arrivalTime,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${train.toStationCode} • ${train.toStationName}',
                    style: TextStyle(
                      fontSize: 12,
                      color:
                          theme.colorScheme.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Class availability interactive tiles
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: train.classes.values.map((c) {
              final totalFare =
                  c.baseFare + (quota == 'TQ' ? c.tatkalSurcharge : 0);
              final statusColor = c.isAvailable
                  ? const Color(0xFF10B981)
                  : (c.isRac
                      ? const Color(0xFFF59E0B)
                      : const Color(0xFFEF4444));
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => onSelectClass(c.classCode),
                child: Container(
                  width: 118,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: isDark ? 0.12 : 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: statusColor.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            c.classCode,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            '₹$totalFare',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        c.status,
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        'Tap to Book • ${c.confirmationChance}%',
                        style: TextStyle(
                          fontSize: 10,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    train.pantryAvailable
                        ? Icons.restaurant_menu
                        : Icons.info_outline,
                    size: 13,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    train.pantryAvailable
                        ? 'IRCTC e-Catering / Pantry Available'
                        : 'e-Catering Available at Stations',
                    style: TextStyle(
                      fontSize: 11,
                      color:
                          theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: onViewSchedule,
                icon: const Icon(Icons.route_outlined, size: 15),
                label: const Text(
                  'Route & Stops',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class TrainScheduleTimelineCard extends StatelessWidget {
  const TrainScheduleTimelineCard({
    super.key,
    required this.train,
  });

  final TrainInfo train;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF3B82F6).withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.schedule, color: Color(0xFF3B82F6), size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${train.trainNumber} • ${train.trainName} Timetable',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 18),
          ...train.routeStops.asMap().entries.map((entry) {
            final idx = entry.key;
            final stop = entry.value;
            final isLast = idx == train.routeStops.length - 1;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: idx == 0 || isLast
                            ? const Color(0xFFF97316)
                            : const Color(0xFF3B82F6),
                      ),
                    ),
                    if (!isLast)
                      Container(
                        width: 2,
                        height: 36,
                        color:
                            const Color(0xFF3B82F6).withValues(alpha: 0.35),
                      ),
                  ],
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${stop.stationName} (${stop.stationCode})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                'Day ${stop.day} • ${stop.distanceKm} km • PF #${stop.platform}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: theme.colorScheme.onSurface
                                      .withValues(alpha: 0.6),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Arr: ${stop.arrivalTime} | Dep: ${stop.departureTime}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (stop.haltMinutes > 0)
                              Text(
                                'Halt: ${stop.haltMinutes}m',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFFF59E0B),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }
}

class BookingDraftReviewCard extends StatelessWidget {
  const BookingDraftReviewCard({
    super.key,
    required this.draft,
    required this.onConfirmAndPay,
    required this.onLaunchIrctcAutofill,
  });

  final BookingDraft draft;
  final void Function(String paymentMethod) onConfirmAndPay;
  final VoidCallback onLaunchIrctcAutofill;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final fb = draft.fareBreakdown;

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFF97316).withValues(alpha: 0.6),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF97316),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'DRAFT • ${draft.draftId}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${draft.trainNumber} — ${draft.trainName}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
              Chip(
                label: Text(
                  '${draft.travelClass} • ${draft.quota}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${draft.fromStationName} (${draft.fromStationCode}) ${draft.departureTime}  →  '
            '${draft.toStationName} (${draft.toStationCode}) ${draft.arrivalTime}  |  Date: ${draft.journeyDate}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
            ),
          ),
          const Divider(height: 20),
          const Text(
            'Passenger Manifest:',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 6),
          ...draft.passengers.asMap().entries.map((entry) {
            final idx = entry.key + 1;
            final p = entry.value;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 11,
                    backgroundColor: const Color(0xFF2563EB),
                    child: Text(
                      '$idx',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${p.fullName} (${p.age} yrs, ${p.gender})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3B82F6).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Berth: ${p.berthPreference} • ${p.foodPreference}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          const Divider(height: 20),
          _fareLine('Base Ticket Fare (${draft.passengers.length} pax)',
              '₹${fb.baseFareTotal}'),
          _fareLine('Reservation & Superfast Charges',
              '₹${fb.reservationCharge + fb.superfastCharge}'),
          if (fb.tatkalCharge > 0)
            _fareLine('Tatkal Quota Charges', '₹${fb.tatkalCharge}'),
          if (fb.cateringCharge > 0)
            _fareLine('Onboard Catering Charges', '₹${fb.cateringCharge}'),
          _fareLine(
              'IRCTC Convenience Fee + GST', '₹${fb.convenienceFeeWithGst}'),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total Payable Amount',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              Text(
                '₹${fb.totalPayable}',
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  color: Color(0xFF10B981),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                ),
                onPressed: onLaunchIrctcAutofill,
                icon: const Icon(Icons.open_in_browser, size: 18),
                label: const Text(
                  'Launch Official IRCTC (MCP Autofill)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  foregroundColor: Colors.white,
                ),
                onPressed: () => onConfirmAndPay('UPI (IRCTC iPay)'),
                icon: const Icon(Icons.verified_user, size: 18),
                label: const Text(
                  'Simulate Instant PNR (UPI)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => onConfirmAndPay('IRCTC eWallet'),
                icon: const Icon(Icons.account_balance_wallet_outlined, size: 16),
                label: const Text('Pay with IRCTC eWallet'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _fareLine(String label, String amount) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12)),
          Text(
            amount,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class ConfirmedTicketErsCard extends StatelessWidget {
  const ConfirmedTicketErsCard({
    super.key,
    required this.ticket,
    required this.onCheckPnr,
    required this.onCancelTicket,
  });

  final ConfirmedTicket ticket;
  final VoidCallback onCheckPnr;
  final VoidCallback onCancelTicket;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final draft = ticket.bookingDraft;
    final isCancelled = ticket.bookingStatus == 'CANCELLED';
    final accentColor =
        isCancelled ? const Color(0xFFEF4444) : const Color(0xFF10B981);

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF062019) : const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accentColor, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    isCancelled ? Icons.cancel : Icons.check_circle,
                    color: accentColor,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isCancelled
                        ? 'IRCTC E-TICKET CANCELLED'
                        : 'IRCTC ELECTRONIC RESERVATION SLIP (ERS)',
                    style: TextStyle(
                      color: accentColor,
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'PNR: ${ticket.pnrNumber}',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          Text(
            '${draft.trainNumber} — ${draft.trainName} (${draft.travelClass} • ${draft.quota})',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 4),
          Text(
            '${draft.fromStationName} (${draft.fromStationCode}) ${draft.departureTime}  →  '
            '${draft.toStationName} (${draft.toStationCode}) ${draft.arrivalTime}  |  Date: ${draft.journeyDate}',
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 12),
          ...ticket.passengerSeats.map((s) {
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? Colors.black26 : Colors.white,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${s.passenger.fullName} (${s.passenger.age}${s.passenger.gender})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${s.currentStatus} • Coach ${s.coach} • Berth #${s.berthNumber} (${s.berthCode})',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: accentColor,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isCancelled
                    ? 'Refund Initiated: ₹${ticket.refundAmount}'
                    : 'Paid: ₹${draft.fareBreakdown.totalPayable} via ${ticket.paymentMethod}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: onCheckPnr,
                    icon: const Icon(Icons.refresh, size: 15),
                    label: const Text('Refresh PNR'),
                  ),
                  if (!isCancelled)
                    TextButton.icon(
                      onPressed: onCancelTicket,
                      icon: const Icon(
                        Icons.cancel_outlined,
                        size: 15,
                        color: Colors.redAccent,
                      ),
                      label: const Text(
                        'Cancel',
                        style: TextStyle(color: Colors.redAccent),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
