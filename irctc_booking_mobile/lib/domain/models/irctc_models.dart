class RailwayStation {
  const RailwayStation({
    required this.code,
    required this.name,
    required this.city,
    required this.state,
    required this.zone,
  });

  final String code;
  final String name;
  final String city;
  final String state;
  final String zone;

  Map<String, dynamic> toJson() => {
        'code': code,
        'name': name,
        'city': city,
        'state': state,
        'zone': zone,
      };

  factory RailwayStation.fromJson(Map<String, dynamic> json) => RailwayStation(
        code: json['code'] as String? ?? '',
        name: json['name'] as String? ?? '',
        city: json['city'] as String? ?? '',
        state: json['state'] as String? ?? '',
        zone: json['zone'] as String? ?? '',
      );
}

class ClassAvailability {
  const ClassAvailability({
    required this.classCode,
    required this.className,
    required this.baseFare,
    required this.tatkalSurcharge,
    required this.status,
    required this.availableSeats,
    required this.confirmationChance,
  });

  final String classCode; // 1A, 2A, 3A, SL, CC, EC, 2S
  final String className;
  final int baseFare;
  final int tatkalSurcharge;
  final String status; // e.g. "AVL 42", "RAC 8", "WL 14"
  final int availableSeats;
  final int confirmationChance; // percentage 0..100

  bool get isAvailable => status.startsWith('AVL');
  bool get isRac => status.startsWith('RAC');

  Map<String, dynamic> toJson() => {
        'classCode': classCode,
        'className': className,
        'baseFare': baseFare,
        'tatkalSurcharge': tatkalSurcharge,
        'status': status,
        'availableSeats': availableSeats,
        'confirmationChance': confirmationChance,
      };

  factory ClassAvailability.fromJson(Map<String, dynamic> json) =>
      ClassAvailability(
        classCode: json['classCode'] as String? ?? '3A',
        className: json['className'] as String? ?? 'AC 3 Tier',
        baseFare: (json['baseFare'] as num?)?.toInt() ?? 0,
        tatkalSurcharge: (json['tatkalSurcharge'] as num?)?.toInt() ?? 0,
        status: json['status'] as String? ?? 'AVL 10',
        availableSeats: (json['availableSeats'] as num?)?.toInt() ?? 10,
        confirmationChance:
            (json['confirmationChance'] as num?)?.toInt() ?? 95,
      );
}

class TrainStationStop {
  const TrainStationStop({
    required this.stationCode,
    required this.stationName,
    required this.arrivalTime,
    required this.departureTime,
    required this.haltMinutes,
    required this.day,
    required this.distanceKm,
    required this.platform,
  });

  final String stationCode;
  final String stationName;
  final String arrivalTime;
  final String departureTime;
  final int haltMinutes;
  final int day;
  final int distanceKm;
  final String platform;

  Map<String, dynamic> toJson() => {
        'stationCode': stationCode,
        'stationName': stationName,
        'arrivalTime': arrivalTime,
        'departureTime': departureTime,
        'haltMinutes': haltMinutes,
        'day': day,
        'distanceKm': distanceKm,
        'platform': platform,
      };

  factory TrainStationStop.fromJson(Map<String, dynamic> json) =>
      TrainStationStop(
        stationCode: json['stationCode'] as String? ?? '',
        stationName: json['stationName'] as String? ?? '',
        arrivalTime: json['arrivalTime'] as String? ?? '--',
        departureTime: json['departureTime'] as String? ?? '--',
        haltMinutes: (json['haltMinutes'] as num?)?.toInt() ?? 0,
        day: (json['day'] as num?)?.toInt() ?? 1,
        distanceKm: (json['distanceKm'] as num?)?.toInt() ?? 0,
        platform: json['platform'] as String? ?? '1',
      );
}

class TrainInfo {
  const TrainInfo({
    required this.trainNumber,
    required this.trainName,
    required this.trainType,
    required this.fromStationCode,
    required this.fromStationName,
    required this.toStationCode,
    required this.toStationName,
    required this.departureTime,
    required this.arrivalTime,
    required this.duration,
    required this.runningDays,
    required this.classes,
    required this.routeStops,
    this.pantryAvailable = true,
    this.rating = 4.5,
  });

  final String trainNumber;
  final String trainName;
  final String trainType;
  final String fromStationCode;
  final String fromStationName;
  final String toStationCode;
  final String toStationName;
  final String departureTime;
  final String arrivalTime;
  final String duration;
  final List<String> runningDays;
  final Map<String, ClassAvailability> classes;
  final List<TrainStationStop> routeStops;
  final bool pantryAvailable;
  final double rating;

  Map<String, dynamic> toJson() => {
        'trainNumber': trainNumber,
        'trainName': trainName,
        'trainType': trainType,
        'fromStationCode': fromStationCode,
        'fromStationName': fromStationName,
        'toStationCode': toStationCode,
        'toStationName': toStationName,
        'departureTime': departureTime,
        'arrivalTime': arrivalTime,
        'duration': duration,
        'runningDays': runningDays,
        'classes': classes.map((k, v) => MapEntry(k, v.toJson())),
        'routeStops': routeStops.map((s) => s.toJson()).toList(),
        'pantryAvailable': pantryAvailable,
        'rating': rating,
      };

  factory TrainInfo.fromJson(Map<String, dynamic> json) {
    final rawClasses = json['classes'] as Map<String, dynamic>? ?? {};
    final parsedClasses = <String, ClassAvailability>{};
    for (final entry in rawClasses.entries) {
      if (entry.value is Map<String, dynamic>) {
        parsedClasses[entry.key] =
            ClassAvailability.fromJson(entry.value as Map<String, dynamic>);
      }
    }
    final rawStops = json['routeStops'] as List<dynamic>? ?? [];
    return TrainInfo(
      trainNumber: json['trainNumber'] as String? ?? '',
      trainName: json['trainName'] as String? ?? '',
      trainType: json['trainType'] as String? ?? 'Superfast',
      fromStationCode: json['fromStationCode'] as String? ?? '',
      fromStationName: json['fromStationName'] as String? ?? '',
      toStationCode: json['toStationCode'] as String? ?? '',
      toStationName: json['toStationName'] as String? ?? '',
      departureTime: json['departureTime'] as String? ?? '',
      arrivalTime: json['arrivalTime'] as String? ?? '',
      duration: json['duration'] as String? ?? '',
      runningDays: (json['runningDays'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      classes: parsedClasses,
      routeStops: rawStops
          .whereType<Map<String, dynamic>>()
          .map(TrainStationStop.fromJson)
          .toList(),
      pantryAvailable: json['pantryAvailable'] as bool? ?? true,
      rating: (json['rating'] as num?)?.toDouble() ?? 4.5,
    );
  }
}

class PassengerProfile {
  const PassengerProfile({
    required this.id,
    required this.fullName,
    required this.age,
    required this.gender,
    this.berthPreference = 'NP',
    this.foodPreference = 'Veg',
    this.idCardType = 'Aadhaar',
    this.idCardNumber = '',
  });

  final String id;
  final String fullName;
  final int age;
  final String gender; // M, F, T
  final String berthPreference; // LB, MB, UB, SL, SU, WS, NP
  final String foodPreference; // Veg, Non-Veg, Jain, No Food
  final String idCardType;
  final String idCardNumber;

  bool get isSeniorCitizen =>
      (gender == 'M' && age >= 60) || (gender == 'F' && age >= 58);

  PassengerProfile copyWith({
    String? id,
    String? fullName,
    int? age,
    String? gender,
    String? berthPreference,
    String? foodPreference,
    String? idCardType,
    String? idCardNumber,
  }) {
    return PassengerProfile(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      berthPreference: berthPreference ?? this.berthPreference,
      foodPreference: foodPreference ?? this.foodPreference,
      idCardType: idCardType ?? this.idCardType,
      idCardNumber: idCardNumber ?? this.idCardNumber,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'fullName': fullName,
        'age': age,
        'gender': gender,
        'berthPreference': berthPreference,
        'foodPreference': foodPreference,
        'idCardType': idCardType,
        'idCardNumber': idCardNumber,
        'isSeniorCitizen': isSeniorCitizen,
      };

  factory PassengerProfile.fromJson(Map<String, dynamic> json) =>
      PassengerProfile(
        id: json['id'] as String? ??
            'pax_${DateTime.now().millisecondsSinceEpoch}',
        fullName: json['fullName'] as String? ??
            json['name'] as String? ??
            'Passenger',
        age: (json['age'] as num?)?.toInt() ?? 28,
        gender: (json['gender'] as String? ?? 'M').toUpperCase(),
        berthPreference:
            (json['berthPreference'] as String? ?? 'NP').toUpperCase(),
        foodPreference: json['foodPreference'] as String? ?? 'Veg',
        idCardType: json['idCardType'] as String? ?? 'Aadhaar',
        idCardNumber: json['idCardNumber'] as String? ?? '',
      );
}

class FareBreakdown {
  const FareBreakdown({
    required this.baseFareTotal,
    required this.reservationCharge,
    required this.superfastCharge,
    required this.tatkalCharge,
    required this.cateringCharge,
    required this.convenienceFeeWithGst,
  });

  final int baseFareTotal;
  final int reservationCharge;
  final int superfastCharge;
  final int tatkalCharge;
  final int cateringCharge;
  final int convenienceFeeWithGst;

  int get totalPayable =>
      baseFareTotal +
      reservationCharge +
      superfastCharge +
      tatkalCharge +
      cateringCharge +
      convenienceFeeWithGst;

  Map<String, dynamic> toJson() => {
        'baseFareTotal': baseFareTotal,
        'reservationCharge': reservationCharge,
        'superfastCharge': superfastCharge,
        'tatkalCharge': tatkalCharge,
        'cateringCharge': cateringCharge,
        'convenienceFeeWithGst': convenienceFeeWithGst,
        'totalPayable': totalPayable,
      };

  factory FareBreakdown.fromJson(Map<String, dynamic> json) => FareBreakdown(
        baseFareTotal: (json['baseFareTotal'] as num?)?.toInt() ?? 0,
        reservationCharge: (json['reservationCharge'] as num?)?.toInt() ?? 0,
        superfastCharge: (json['superfastCharge'] as num?)?.toInt() ?? 0,
        tatkalCharge: (json['tatkalCharge'] as num?)?.toInt() ?? 0,
        cateringCharge: (json['cateringCharge'] as num?)?.toInt() ?? 0,
        convenienceFeeWithGst:
            (json['convenienceFeeWithGst'] as num?)?.toInt() ?? 0,
      );
}

class BookingDraft {
  const BookingDraft({
    required this.draftId,
    required this.trainNumber,
    required this.trainName,
    required this.fromStationCode,
    required this.fromStationName,
    required this.toStationCode,
    required this.toStationName,
    required this.departureTime,
    required this.arrivalTime,
    required this.journeyDate,
    required this.travelClass,
    required this.quota,
    required this.passengers,
    required this.contactEmail,
    required this.contactPhone,
    required this.fareBreakdown,
    this.considerAutoUpgradation = true,
    this.bookOnlyIfConfirmBerths = true,
  });

  final String draftId;
  final String trainNumber;
  final String trainName;
  final String fromStationCode;
  final String fromStationName;
  final String toStationCode;
  final String toStationName;
  final String departureTime;
  final String arrivalTime;
  final String journeyDate; // YYYY-MM-DD
  final String travelClass; // 1A, 2A, 3A, SL, CC, EC
  final String quota; // GN, TQ, PT, LD, SS
  final List<PassengerProfile> passengers;
  final String contactEmail;
  final String contactPhone;
  final FareBreakdown fareBreakdown;
  final bool considerAutoUpgradation;
  final bool bookOnlyIfConfirmBerths;

  Map<String, dynamic> toJson() => {
        'draftId': draftId,
        'trainNumber': trainNumber,
        'trainName': trainName,
        'fromStationCode': fromStationCode,
        'fromStationName': fromStationName,
        'toStationCode': toStationCode,
        'toStationName': toStationName,
        'departureTime': departureTime,
        'arrivalTime': arrivalTime,
        'journeyDate': journeyDate,
        'travelClass': travelClass,
        'quota': quota,
        'passengers': passengers.map((p) => p.toJson()).toList(),
        'contactEmail': contactEmail,
        'contactPhone': contactPhone,
        'fareBreakdown': fareBreakdown.toJson(),
        'considerAutoUpgradation': considerAutoUpgradation,
        'bookOnlyIfConfirmBerths': bookOnlyIfConfirmBerths,
      };

  factory BookingDraft.fromJson(Map<String, dynamic> json) => BookingDraft(
        draftId: json['draftId'] as String? ?? '',
        trainNumber: json['trainNumber'] as String? ?? '',
        trainName: json['trainName'] as String? ?? '',
        fromStationCode: json['fromStationCode'] as String? ?? '',
        fromStationName: json['fromStationName'] as String? ?? '',
        toStationCode: json['toStationCode'] as String? ?? '',
        toStationName: json['toStationName'] as String? ?? '',
        departureTime: json['departureTime'] as String? ?? '',
        arrivalTime: json['arrivalTime'] as String? ?? '',
        journeyDate: json['journeyDate'] as String? ?? '',
        travelClass: json['travelClass'] as String? ?? '3A',
        quota: json['quota'] as String? ?? 'GN',
        passengers: (json['passengers'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(PassengerProfile.fromJson)
            .toList(),
        contactEmail: json['contactEmail'] as String? ?? 'traveller@irctc.co.in',
        contactPhone: json['contactPhone'] as String? ?? '9876543210',
        fareBreakdown: FareBreakdown.fromJson(
          json['fareBreakdown'] as Map<String, dynamic>? ?? const {},
        ),
        considerAutoUpgradation:
            json['considerAutoUpgradation'] as bool? ?? true,
        bookOnlyIfConfirmBerths:
            json['bookOnlyIfConfirmBerths'] as bool? ?? true,
      );
}

class BookedPassengerSeat {
  const BookedPassengerSeat({
    required this.passenger,
    required this.bookingStatus,
    required this.currentStatus,
    required this.coach,
    required this.berthNumber,
    required this.berthCode,
  });

  final PassengerProfile passenger;
  final String bookingStatus; // CNF, RAC, WL
  final String currentStatus; // CNF, RAC, WL, CAN
  final String coach; // B4, A1, S6, C2, H1
  final int berthNumber;
  final String berthCode; // LB, MB, UB, SL, SU, WS

  Map<String, dynamic> toJson() => {
        'passenger': passenger.toJson(),
        'bookingStatus': bookingStatus,
        'currentStatus': currentStatus,
        'coach': coach,
        'berthNumber': berthNumber,
        'berthCode': berthCode,
      };

  factory BookedPassengerSeat.fromJson(Map<String, dynamic> json) =>
      BookedPassengerSeat(
        passenger: PassengerProfile.fromJson(
          json['passenger'] as Map<String, dynamic>? ?? const {},
        ),
        bookingStatus: json['bookingStatus'] as String? ?? 'CNF',
        currentStatus: json['currentStatus'] as String? ?? 'CNF',
        coach: json['coach'] as String? ?? 'B1',
        berthNumber: (json['berthNumber'] as num?)?.toInt() ?? 12,
        berthCode: json['berthCode'] as String? ?? 'LB',
      );
}

class ConfirmedTicket {
  const ConfirmedTicket({
    required this.pnrNumber,
    required this.transactionId,
    required this.bookingDraft,
    required this.passengerSeats,
    required this.bookedAtIso,
    required this.bookingStatus,
    this.paymentMethod = 'UPI (IRCTC iPay)',
    this.chartPrepared = false,
    this.refundAmount = 0,
  });

  final String pnrNumber;
  final String transactionId;
  final BookingDraft bookingDraft;
  final List<BookedPassengerSeat> passengerSeats;
  final String bookedAtIso;
  final String bookingStatus; // CONFIRMED, RAC, CANCELLED
  final String paymentMethod;
  final bool chartPrepared;
  final int refundAmount;

  ConfirmedTicket copyWith({
    String? bookingStatus,
    List<BookedPassengerSeat>? passengerSeats,
    bool? chartPrepared,
    int? refundAmount,
  }) {
    return ConfirmedTicket(
      pnrNumber: pnrNumber,
      transactionId: transactionId,
      bookingDraft: bookingDraft,
      passengerSeats: passengerSeats ?? this.passengerSeats,
      bookedAtIso: bookedAtIso,
      bookingStatus: bookingStatus ?? this.bookingStatus,
      paymentMethod: paymentMethod,
      chartPrepared: chartPrepared ?? this.chartPrepared,
      refundAmount: refundAmount ?? this.refundAmount,
    );
  }

  Map<String, dynamic> toJson() => {
        'pnrNumber': pnrNumber,
        'transactionId': transactionId,
        'bookingDraft': bookingDraft.toJson(),
        'passengerSeats': passengerSeats.map((s) => s.toJson()).toList(),
        'bookedAtIso': bookedAtIso,
        'bookingStatus': bookingStatus,
        'paymentMethod': paymentMethod,
        'chartPrepared': chartPrepared,
        'refundAmount': refundAmount,
      };

  factory ConfirmedTicket.fromJson(Map<String, dynamic> json) =>
      ConfirmedTicket(
        pnrNumber: json['pnrNumber'] as String? ?? '',
        transactionId: json['transactionId'] as String? ?? '',
        bookingDraft: BookingDraft.fromJson(
          json['bookingDraft'] as Map<String, dynamic>? ?? const {},
        ),
        passengerSeats: (json['passengerSeats'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(BookedPassengerSeat.fromJson)
            .toList(),
        bookedAtIso: json['bookedAtIso'] as String? ?? '',
        bookingStatus: json['bookingStatus'] as String? ?? 'CONFIRMED',
        paymentMethod:
            json['paymentMethod'] as String? ?? 'UPI (IRCTC iPay)',
        chartPrepared: json['chartPrepared'] as bool? ?? false,
        refundAmount: (json['refundAmount'] as num?)?.toInt() ?? 0,
      );
}

class IrctcAutofillHandoffPayload {
  const IrctcAutofillHandoffPayload({
    required this.handoffId,
    required this.draft,
    required this.officialIrctcUrl,
    required this.confirmTktDeepLinkUrl,
    required this.ixigoDeepLinkUrl,
    required this.angularAutofillScript,
    required this.domFieldMappings,
  });

  final String handoffId;
  final BookingDraft draft;
  final String officialIrctcUrl;
  final String confirmTktDeepLinkUrl;
  final String ixigoDeepLinkUrl;
  final String angularAutofillScript;
  final List<Map<String, String>> domFieldMappings;

  Map<String, dynamic> toJson() => {
        'handoffId': handoffId,
        'draft': draft.toJson(),
        'officialIrctcUrl': officialIrctcUrl,
        'confirmTktDeepLinkUrl': confirmTktDeepLinkUrl,
        'ixigoDeepLinkUrl': ixigoDeepLinkUrl,
        'angularAutofillScript': angularAutofillScript,
        'domFieldMappings': domFieldMappings,
      };

  factory IrctcAutofillHandoffPayload.fromJson(Map<String, dynamic> json) =>
      IrctcAutofillHandoffPayload(
        handoffId: json['handoffId'] as String? ?? 'HND-1001',
        draft: BookingDraft.fromJson(
          json['draft'] as Map<String, dynamic>? ?? const {},
        ),
        officialIrctcUrl: json['officialIrctcUrl'] as String? ??
            'https://www.irctc.co.in/nget/train-search',
        confirmTktDeepLinkUrl:
            json['confirmTktDeepLinkUrl'] as String? ?? '',
        ixigoDeepLinkUrl: json['ixigoDeepLinkUrl'] as String? ?? '',
        angularAutofillScript:
            json['angularAutofillScript'] as String? ?? '',
        domFieldMappings:
            (json['domFieldMappings'] as List<dynamic>? ?? const [])
                .whereType<Map>()
                .map((m) => m.map((k, v) => MapEntry(k.toString(), v.toString())))
                .toList(),
      );
}

class McpToolCallTrace {
  const McpToolCallTrace({
    required this.id,
    required this.toolName,
    required this.arguments,
    required this.result,
    required this.durationMs,
    required this.timestamp,
    this.isError = false,
  });

  final String id;
  final String toolName;
  final Map<String, dynamic> arguments;
  final Map<String, dynamic> result;
  final int durationMs;
  final DateTime timestamp;
  final bool isError;
}

enum ChatRole { user, assistant, system }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.timestamp,
    this.toolTraces = const [],
    this.attachedTrains = const [],
    this.attachedSchedule,
    this.attachedDraft,
    this.attachedTicket,
    this.attachedHandoff,
    this.suggestedReplies = const [],
    this.journeyDate,
    this.selectedQuota = 'GN',
  });

  final String id;
  final ChatRole role;
  final String text;
  final DateTime timestamp;
  final List<McpToolCallTrace> toolTraces;
  final List<TrainInfo> attachedTrains;
  final TrainInfo? attachedSchedule;
  final BookingDraft? attachedDraft;
  final ConfirmedTicket? attachedTicket;
  final IrctcAutofillHandoffPayload? attachedHandoff;
  final List<String> suggestedReplies;
  final String? journeyDate;
  final String selectedQuota;
}
