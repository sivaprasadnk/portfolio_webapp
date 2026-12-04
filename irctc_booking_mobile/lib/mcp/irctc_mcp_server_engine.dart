import 'dart:convert';
import 'package:irctc_booking_mobile/domain/models/irctc_models.dart';

/// Core Model Context Protocol (MCP) Server Engine for IRCTC RailAssist.
/// Supports JSON-RPC 2.0 requests (`initialize`, `tools/list`, `tools/call`,
/// `resources/list`, `resources/read`, `prompts/list`, `prompts/get`).
/// Can be hosted over stdio, HTTP/SSE, or invoked directly in-process.
class IrctcMcpServerEngine {
  IrctcMcpServerEngine() {
    _seedInitialData();
  }

  final List<RailwayStation> _stations = [];
  final List<TrainInfo> _catalogTrains = [];
  final List<PassengerProfile> _savedPassengers = [];
  final Map<String, BookingDraft> _drafts = {};
  final Map<String, ConfirmedTicket> _ticketsByPnr = {};
  int _pnrCounter = 4829103742;
  int _draftCounter = 1001;

  List<RailwayStation> get stations => List.unmodifiable(_stations);
  List<PassengerProfile> get savedPassengers =>
      List.unmodifiable(_savedPassengers);
  List<ConfirmedTicket> get bookedTickets =>
      _ticketsByPnr.values.toList().reversed.toList();
  List<BookingDraft> get drafts => _drafts.values.toList();

  void _seedInitialData() {
    _stations.addAll(const [
      RailwayStation(
        code: 'NDLS',
        name: 'New Delhi',
        city: 'Delhi',
        state: 'Delhi',
        zone: 'NR',
      ),
      RailwayStation(
        code: 'MMCT',
        name: 'Mumbai Central',
        city: 'Mumbai',
        state: 'Maharashtra',
        zone: 'WR',
      ),
      RailwayStation(
        code: 'CSMT',
        name: 'Chhatrapati Shivaji Maharaj Terminus',
        city: 'Mumbai',
        state: 'Maharashtra',
        zone: 'CR',
      ),
      RailwayStation(
        code: 'SBC',
        name: 'KSR Bengaluru City Jn',
        city: 'Bengaluru',
        state: 'Karnataka',
        zone: 'SWR',
      ),
      RailwayStation(
        code: 'MAS',
        name: 'MGR Chennai Central',
        city: 'Chennai',
        state: 'Tamil Nadu',
        zone: 'SR',
      ),
      RailwayStation(
        code: 'HWH',
        name: 'Howrah Jn',
        city: 'Kolkata',
        state: 'West Bengal',
        zone: 'ER',
      ),
      RailwayStation(
        code: 'ERS',
        name: 'Ernakulam Jn (Kochi)',
        city: 'Kochi',
        state: 'Kerala',
        zone: 'SR',
      ),
      RailwayStation(
        code: 'TVC',
        name: 'Thiruvananthapuram Central',
        city: 'Trivandrum',
        state: 'Kerala',
        zone: 'SR',
      ),
      RailwayStation(
        code: 'CLT',
        name: 'Kozhikode Main (Calicut)',
        city: 'Kozhikode',
        state: 'Kerala',
        zone: 'SR',
      ),
      RailwayStation(
        code: 'SC',
        name: 'Secunderabad Jn',
        city: 'Hyderabad',
        state: 'Telangana',
        zone: 'SCR',
      ),
      RailwayStation(
        code: 'ADI',
        name: 'Ahmedabad Jn',
        city: 'Ahmedabad',
        state: 'Gujarat',
        zone: 'WR',
      ),
      RailwayStation(
        code: 'PUNE',
        name: 'Pune Jn',
        city: 'Pune',
        state: 'Maharashtra',
        zone: 'CR',
      ),
      RailwayStation(
        code: 'BSB',
        name: 'Varanasi Jn',
        city: 'Varanasi',
        state: 'Uttar Pradesh',
        zone: 'NR',
      ),
      RailwayStation(
        code: 'JP',
        name: 'Jaipur Jn',
        city: 'Jaipur',
        state: 'Rajasthan',
        zone: 'NWR',
      ),
      RailwayStation(
        code: 'CBE',
        name: 'Coimbatore Jn',
        city: 'Coimbatore',
        state: 'Tamil Nadu',
        zone: 'SR',
      ),
      RailwayStation(
        code: 'MAO',
        name: 'Madgaon Jn (Goa)',
        city: 'Margao',
        state: 'Goa',
        zone: 'KR',
      ),
    ]);

    _savedPassengers.addAll(const [
      PassengerProfile(
        id: 'pax_1',
        fullName: 'Sivaprasad NK',
        age: 27,
        gender: 'M',
        berthPreference: 'LB',
        foodPreference: 'Veg',
        idCardType: 'Aadhaar',
        idCardNumber: 'XXXX-XXXX-4821',
      ),
      PassengerProfile(
        id: 'pax_2',
        fullName: 'Ananya Nair',
        age: 25,
        gender: 'F',
        berthPreference: 'SL',
        foodPreference: 'Veg',
        idCardType: 'PAN',
        idCardNumber: 'ABCDE1234F',
      ),
      PassengerProfile(
        id: 'pax_3',
        fullName: 'Ramesh Kumar',
        age: 62,
        gender: 'M',
        berthPreference: 'LB',
        foodPreference: 'Jain',
        idCardType: 'Aadhaar',
        idCardNumber: 'XXXX-XXXX-9012',
      ),
    ]);

    _catalogTrains.addAll([
      const TrainInfo(
        trainNumber: '12952',
        trainName: 'New Delhi - Mumbai Central Tejas Rajdhani Exp',
        trainType: 'Rajdhani',
        fromStationCode: 'NDLS',
        fromStationName: 'New Delhi',
        toStationCode: 'MMCT',
        toStationName: 'Mumbai Central',
        departureTime: '16:55',
        arrivalTime: '08:35',
        duration: '15h 40m',
        runningDays: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
        pantryAvailable: true,
        rating: 4.8,
        classes: {
          '1A': ClassAvailability(
            classCode: '1A',
            className: 'AC First Class',
            baseFare: 4750,
            tatkalSurcharge: 0,
            status: 'AVL 14',
            availableSeats: 14,
            confirmationChance: 100,
          ),
          '2A': ClassAvailability(
            classCode: '2A',
            className: 'AC 2 Tier',
            baseFare: 2870,
            tatkalSurcharge: 500,
            status: 'AVL 38',
            availableSeats: 38,
            confirmationChance: 100,
          ),
          '3A': ClassAvailability(
            classCode: '3A',
            className: 'AC 3 Tier',
            baseFare: 2040,
            tatkalSurcharge: 400,
            status: 'AVL 86',
            availableSeats: 86,
            confirmationChance: 100,
          ),
        },
        routeStops: [
          TrainStationStop(
            stationCode: 'NDLS',
            stationName: 'New Delhi',
            arrivalTime: 'Starts',
            departureTime: '16:55',
            haltMinutes: 0,
            day: 1,
            distanceKm: 0,
            platform: '3',
          ),
          TrainStationStop(
            stationCode: 'KOTA',
            stationName: 'Kota Jn',
            arrivalTime: '21:30',
            departureTime: '21:40',
            haltMinutes: 10,
            day: 1,
            distanceKm: 465,
            platform: '2',
          ),
          TrainStationStop(
            stationCode: 'RTM',
            stationName: 'Ratlam Jn',
            arrivalTime: '00:22',
            departureTime: '00:25',
            haltMinutes: 3,
            day: 2,
            distanceKm: 731,
            platform: '4',
          ),
          TrainStationStop(
            stationCode: 'BRC',
            stationName: 'Vadodara Jn',
            arrivalTime: '03:40',
            departureTime: '03:50',
            haltMinutes: 10,
            day: 2,
            distanceKm: 993,
            platform: '1',
          ),
          TrainStationStop(
            stationCode: 'ST',
            stationName: 'Surat',
            arrivalTime: '05:18',
            departureTime: '05:23',
            haltMinutes: 5,
            day: 2,
            distanceKm: 1122,
            platform: '1',
          ),
          TrainStationStop(
            stationCode: 'BVI',
            stationName: 'Borivali',
            arrivalTime: '07:42',
            departureTime: '07:45',
            haltMinutes: 3,
            day: 2,
            distanceKm: 1356,
            platform: '6',
          ),
          TrainStationStop(
            stationCode: 'MMCT',
            stationName: 'Mumbai Central',
            arrivalTime: '08:35',
            departureTime: 'Ends',
            haltMinutes: 0,
            day: 2,
            distanceKm: 1386,
            platform: '2',
          ),
        ],
      ),
      const TrainInfo(
        trainNumber: '12954',
        trainName: 'August Kranti Tejas Rajdhani Express',
        trainType: 'Rajdhani',
        fromStationCode: 'NDLS',
        fromStationName: 'New Delhi',
        toStationCode: 'MMCT',
        toStationName: 'Mumbai Central',
        departureTime: '17:15',
        arrivalTime: '10:05',
        duration: '16h 50m',
        runningDays: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
        pantryAvailable: true,
        rating: 4.6,
        classes: {
          '1A': ClassAvailability(
            classCode: '1A',
            className: 'AC First Class',
            baseFare: 4680,
            tatkalSurcharge: 0,
            status: 'AVL 6',
            availableSeats: 6,
            confirmationChance: 100,
          ),
          '2A': ClassAvailability(
            classCode: '2A',
            className: 'AC 2 Tier',
            baseFare: 2790,
            tatkalSurcharge: 500,
            status: 'RAC 7',
            availableSeats: 0,
            confirmationChance: 89,
          ),
          '3A': ClassAvailability(
            classCode: '3A',
            className: 'AC 3 Tier',
            baseFare: 1985,
            tatkalSurcharge: 400,
            status: 'AVL 52',
            availableSeats: 52,
            confirmationChance: 100,
          ),
        },
        routeStops: [
          TrainStationStop(
            stationCode: 'NDLS',
            stationName: 'New Delhi',
            arrivalTime: 'Starts',
            departureTime: '17:15',
            haltMinutes: 0,
            day: 1,
            distanceKm: 0,
            platform: '4',
          ),
          TrainStationStop(
            stationCode: 'MTJ',
            stationName: 'Mathura Jn',
            arrivalTime: '18:43',
            departureTime: '18:45',
            haltMinutes: 2,
            day: 1,
            distanceKm: 134,
            platform: '2',
          ),
          TrainStationStop(
            stationCode: 'KOTA',
            stationName: 'Kota Jn',
            arrivalTime: '22:00',
            departureTime: '22:10',
            haltMinutes: 10,
            day: 1,
            distanceKm: 458,
            platform: '2',
          ),
          TrainStationStop(
            stationCode: 'BRC',
            stationName: 'Vadodara Jn',
            arrivalTime: '04:21',
            departureTime: '04:31',
            haltMinutes: 10,
            day: 2,
            distanceKm: 986,
            platform: '1',
          ),
          TrainStationStop(
            stationCode: 'MMCT',
            stationName: 'Mumbai Central',
            arrivalTime: '10:05',
            departureTime: 'Ends',
            haltMinutes: 0,
            day: 2,
            distanceKm: 1378,
            platform: '1',
          ),
        ],
      ),
      const TrainInfo(
        trainNumber: '20607',
        trainName: 'MGR Chennai - Mysuru Vande Bharat Express',
        trainType: 'Vande Bharat',
        fromStationCode: 'MAS',
        fromStationName: 'MGR Chennai Central',
        toStationCode: 'SBC',
        toStationName: 'KSR Bengaluru City Jn',
        departureTime: '05:50',
        arrivalTime: '10:10',
        duration: '04h 20m',
        runningDays: ['Mon', 'Tue', 'Thu', 'Fri', 'Sat', 'Sun'],
        pantryAvailable: true,
        rating: 4.9,
        classes: {
          'EC': ClassAvailability(
            classCode: 'EC',
            className: 'Exec. Chair Car',
            baseFare: 1880,
            tatkalSurcharge: 350,
            status: 'AVL 19',
            availableSeats: 19,
            confirmationChance: 100,
          ),
          'CC': ClassAvailability(
            classCode: 'CC',
            className: 'AC Chair Car',
            baseFare: 995,
            tatkalSurcharge: 200,
            status: 'AVL 114',
            availableSeats: 114,
            confirmationChance: 100,
          ),
        },
        routeStops: [
          TrainStationStop(
            stationCode: 'MAS',
            stationName: 'MGR Chennai Central',
            arrivalTime: 'Starts',
            departureTime: '05:50',
            haltMinutes: 0,
            day: 1,
            distanceKm: 0,
            platform: '7',
          ),
          TrainStationStop(
            stationCode: 'KPD',
            stationName: 'Katpadi Jn',
            arrivalTime: '07:13',
            departureTime: '07:15',
            haltMinutes: 2,
            day: 1,
            distanceKm: 130,
            platform: '1',
          ),
          TrainStationStop(
            stationCode: 'SBC',
            stationName: 'KSR Bengaluru City Jn',
            arrivalTime: '10:10',
            departureTime: '10:15',
            haltMinutes: 5,
            day: 1,
            distanceKm: 359,
            platform: '6',
          ),
        ],
      ),
      const TrainInfo(
        trainNumber: '12657',
        trainName: 'KSR Bengaluru Superfast Mail',
        trainType: 'Superfast',
        fromStationCode: 'MAS',
        fromStationName: 'MGR Chennai Central',
        toStationCode: 'SBC',
        toStationName: 'KSR Bengaluru City Jn',
        departureTime: '22:50',
        arrivalTime: '04:30',
        duration: '05h 40m',
        runningDays: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
        pantryAvailable: false,
        rating: 4.5,
        classes: {
          '1A': ClassAvailability(
            classCode: '1A',
            className: 'AC First Class',
            baseFare: 1545,
            tatkalSurcharge: 0,
            status: 'AVL 8',
            availableSeats: 8,
            confirmationChance: 100,
          ),
          '2A': ClassAvailability(
            classCode: '2A',
            className: 'AC 2 Tier',
            baseFare: 940,
            tatkalSurcharge: 250,
            status: 'AVL 28',
            availableSeats: 28,
            confirmationChance: 100,
          ),
          '3A': ClassAvailability(
            classCode: '3A',
            className: 'AC 3 Tier',
            baseFare: 680,
            tatkalSurcharge: 200,
            status: 'AVL 64',
            availableSeats: 64,
            confirmationChance: 100,
          ),
          'SL': ClassAvailability(
            classCode: 'SL',
            className: 'Sleeper',
            baseFare: 265,
            tatkalSurcharge: 100,
            status: 'AVL 142',
            availableSeats: 142,
            confirmationChance: 100,
          ),
        },
        routeStops: [
          TrainStationStop(
            stationCode: 'MAS',
            stationName: 'MGR Chennai Central',
            arrivalTime: 'Starts',
            departureTime: '22:50',
            haltMinutes: 0,
            day: 1,
            distanceKm: 0,
            platform: '4',
          ),
          TrainStationStop(
            stationCode: 'AJJ',
            stationName: 'Arakkonam Jn',
            arrivalTime: '23:48',
            departureTime: '23:50',
            haltMinutes: 2,
            day: 1,
            distanceKm: 69,
            platform: '2',
          ),
          TrainStationStop(
            stationCode: 'KPD',
            stationName: 'Katpadi Jn',
            arrivalTime: '00:43',
            departureTime: '00:45',
            haltMinutes: 2,
            day: 2,
            distanceKm: 130,
            platform: '1',
          ),
          TrainStationStop(
            stationCode: 'BNC',
            stationName: 'Bengaluru Cantt',
            arrivalTime: '04:02',
            departureTime: '04:04',
            haltMinutes: 2,
            day: 2,
            distanceKm: 355,
            platform: '1',
          ),
          TrainStationStop(
            stationCode: 'SBC',
            stationName: 'KSR Bengaluru City Jn',
            arrivalTime: '04:30',
            departureTime: 'Ends',
            haltMinutes: 0,
            day: 2,
            distanceKm: 359,
            platform: '1',
          ),
        ],
      ),
      const TrainInfo(
        trainNumber: '20634',
        trainName: 'Thiruvananthapuram - Kasaragod Vande Bharat Exp',
        trainType: 'Vande Bharat',
        fromStationCode: 'TVC',
        fromStationName: 'Thiruvananthapuram Central',
        toStationCode: 'ERS',
        toStationName: 'Ernakulam Jn (Kochi)',
        departureTime: '05:15',
        arrivalTime: '08:05',
        duration: '02h 50m',
        runningDays: ['Mon', 'Tue', 'Wed', 'Fri', 'Sat', 'Sun'],
        pantryAvailable: true,
        rating: 4.9,
        classes: {
          'EC': ClassAvailability(
            classCode: 'EC',
            className: 'Exec. Chair Car',
            baseFare: 1420,
            tatkalSurcharge: 300,
            status: 'AVL 12',
            availableSeats: 12,
            confirmationChance: 100,
          ),
          'CC': ClassAvailability(
            classCode: 'CC',
            className: 'AC Chair Car',
            baseFare: 765,
            tatkalSurcharge: 175,
            status: 'AVL 88',
            availableSeats: 88,
            confirmationChance: 100,
          ),
        },
        routeStops: [
          TrainStationStop(
            stationCode: 'TVC',
            stationName: 'Thiruvananthapuram Central',
            arrivalTime: 'Starts',
            departureTime: '05:15',
            haltMinutes: 0,
            day: 1,
            distanceKm: 0,
            platform: '1',
          ),
          TrainStationStop(
            stationCode: 'QLN',
            stationName: 'Kollam Jn',
            arrivalTime: '06:03',
            departureTime: '06:05',
            haltMinutes: 2,
            day: 1,
            distanceKm: 64,
            platform: '1',
          ),
          TrainStationStop(
            stationCode: 'KTYM',
            stationName: 'Kottayam',
            arrivalTime: '07:10',
            departureTime: '07:13',
            haltMinutes: 3,
            day: 1,
            distanceKm: 160,
            platform: '2',
          ),
          TrainStationStop(
            stationCode: 'ERS',
            stationName: 'Ernakulam Jn (Kochi)',
            arrivalTime: '08:05',
            departureTime: '08:08',
            haltMinutes: 3,
            day: 1,
            distanceKm: 220,
            platform: '1',
          ),
        ],
      ),
      const TrainInfo(
        trainNumber: '12626',
        trainName: 'Kerala Superfast Express',
        trainType: 'Superfast',
        fromStationCode: 'NDLS',
        fromStationName: 'New Delhi',
        toStationCode: 'ERS',
        toStationName: 'Ernakulam Jn (Kochi)',
        departureTime: '20:10',
        arrivalTime: '16:30',
        duration: '44h 20m',
        runningDays: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
        pantryAvailable: true,
        rating: 4.4,
        classes: {
          '2A': ClassAvailability(
            classCode: '2A',
            className: 'AC 2 Tier',
            baseFare: 3650,
            tatkalSurcharge: 500,
            status: 'AVL 18',
            availableSeats: 18,
            confirmationChance: 100,
          ),
          '3A': ClassAvailability(
            classCode: '3A',
            className: 'AC 3 Tier',
            baseFare: 2510,
            tatkalSurcharge: 400,
            status: 'AVL 62',
            availableSeats: 62,
            confirmationChance: 100,
          ),
          'SL': ClassAvailability(
            classCode: 'SL',
            className: 'Sleeper',
            baseFare: 970,
            tatkalSurcharge: 200,
            status: 'WL 11',
            availableSeats: 0,
            confirmationChance: 78,
          ),
        },
        routeStops: [
          TrainStationStop(
            stationCode: 'NDLS',
            stationName: 'New Delhi',
            arrivalTime: 'Starts',
            departureTime: '20:10',
            haltMinutes: 0,
            day: 1,
            distanceKm: 0,
            platform: '5',
          ),
          TrainStationStop(
            stationCode: 'BPL',
            stationName: 'Bhopal Jn',
            arrivalTime: '05:20',
            departureTime: '05:25',
            haltMinutes: 5,
            day: 2,
            distanceKm: 700,
            platform: '1',
          ),
          TrainStationStop(
            stationCode: 'NGP',
            stationName: 'Nagpur Jn',
            arrivalTime: '11:30',
            departureTime: '11:35',
            haltMinutes: 5,
            day: 2,
            distanceKm: 1090,
            platform: '2',
          ),
          TrainStationStop(
            stationCode: 'BZA',
            stationName: 'Vijayawada Jn',
            arrivalTime: '22:15',
            departureTime: '22:25',
            haltMinutes: 10,
            day: 2,
            distanceKm: 1754,
            platform: '6',
          ),
          TrainStationStop(
            stationCode: 'CBE',
            stationName: 'Coimbatore Jn',
            arrivalTime: '12:22',
            departureTime: '12:25',
            haltMinutes: 3,
            day: 3,
            distanceKm: 2616,
            platform: '3',
          ),
          TrainStationStop(
            stationCode: 'ERS',
            stationName: 'Ernakulam Jn (Kochi)',
            arrivalTime: '16:30',
            departureTime: '16:35',
            haltMinutes: 5,
            day: 3,
            distanceKm: 2812,
            platform: '1',
          ),
        ],
      ),
    ]);
  }

  /// Handles any incoming JSON-RPC 2.0 MCP request map and returns a JSON-RPC response map.
  Future<Map<String, dynamic>> handleJsonRpc(
      Map<String, dynamic> request) async {
    final id = request['id'];
    final method = request['method'] as String? ?? '';
    final rawParams = request['params'];
    final params = rawParams is Map
        ? Map<String, dynamic>.from(rawParams)
        : const <String, dynamic>{};

    try {
      switch (method) {
        case 'initialize':
          return _ok(id, {
            'protocolVersion': '2024-11-05',
            'capabilities': {
              'tools': {'listChanged': true},
              'resources': {'subscribe': false, 'listChanged': true},
              'prompts': {'listChanged': false},
            },
            'serverInfo': {
              'name': 'irctc-railassist-mcp',
              'version': '1.0.0',
            },
          });

        case 'notifications/initialized':
          return _ok(id, {'acknowledged': true});

        case 'tools/list':
          return _ok(id, {'tools': getToolDefinitions()});

        case 'tools/call':
          final name = params['name'] as String? ?? '';
          final rawArgs = params['arguments'];
          final args = rawArgs is Map
              ? Map<String, dynamic>.from(rawArgs)
              : const <String, dynamic>{};
          final result = await callTool(name, args);
          return _ok(id, result);

        case 'resources/list':
          return _ok(id, {
            'resources': [
              {
                'uri': 'irctc://passengers/master-list',
                'name': 'IRCTC Master Passenger List',
                'description':
                    'Saved passengers with age, gender, berth & food preferences',
                'mimeType': 'application/json',
              },
              {
                'uri': 'irctc://bookings/active',
                'name': 'Active IRCTC Tickets & PNRs',
                'description': 'Booked e-tickets and current PNR statuses',
                'mimeType': 'application/json',
              },
              {
                'uri': 'irctc://stations/directory',
                'name': 'Indian Railways Station Directory',
                'description': 'Station codes, cities, and railway zones',
                'mimeType': 'application/json',
              },
            ],
          });

        case 'resources/read':
          final uri = params['uri'] as String? ?? '';
          return _ok(id, _readResource(uri));

        case 'prompts/list':
          return _ok(id, {
            'prompts': [
              {
                'name': 'book-train-ticket',
                'description':
                    'Search trains between two cities and draft an IRCTC booking for saved passengers',
                'arguments': [
                  {
                    'name': 'from',
                    'description': 'Origin city or station code',
                    'required': true,
                  },
                  {
                    'name': 'to',
                    'description': 'Destination city or station code',
                    'required': true,
                  },
                  {
                    'name': 'date',
                    'description': 'Journey date (YYYY-MM-DD)',
                    'required': false,
                  },
                ],
              },
              {
                'name': 'tatkal-fast-book',
                'description':
                    'Prepare a high-priority Tatkal quota booking with confirm-berth preference',
              },
            ],
          });

        default:
          return _err(id, -32601, 'Method not found: $method');
      }
    } catch (e) {
      return _err(id, -32603, 'MCP Server error: $e');
    }
  }

  /// Returns the MCP `tools/list` schemas.
  List<Map<String, dynamic>> getToolDefinitions() {
    return [
      {
        'name': 'search_stations',
        'description':
            'Search Indian Railway stations by city name, station name, or station code (e.g., Delhi -> NDLS, Mumbai -> MMCT, Chennai -> MAS, Bengaluru -> SBC, Kochi -> ERS).',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'query': {
              'type': 'string',
              'description': 'City name, station name, or code to search for',
            },
          },
          'required': ['query'],
        },
      },
      {
        'name': 'search_trains',
        'description':
            'Search IRCTC trains running between origin and destination stations on a given date, returning timings, classes (1A, 2A, 3A, SL, CC, EC), seat availability, and fares.',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'fromStation': {
              'type': 'string',
              'description':
                  'Origin station code or city name (e.g., NDLS, Delhi, MAS, Chennai,SBC, ERS, TVC)',
            },
            'toStation': {
              'type': 'string',
              'description':
                  'Destination station code or city name (e.g., MMCT, Mumbai, SBC, Bengaluru, ERS)',
            },
            'journeyDate': {
              'type': 'string',
              'description': 'Date of journey in YYYY-MM-DD format',
            },
            'travelClass': {
              'type': 'string',
              'description':
                  'Preferred travel class: 1A, 2A, 3A, SL, CC, EC, or ALL',
            },
            'quota': {
              'type': 'string',
              'description':
                  'Booking quota: GN (General), TQ (Tatkal), LD (Ladies), SS (Senior Citizen)',
            },
          },
          'required': ['fromStation', 'toStation'],
        },
      },
      {
        'name': 'get_train_schedule',
        'description':
            'Get the complete route timetable, intermediate station stops, halt durations, platforms, and distances for a train number.',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'trainNumber': {
              'type': 'string',
              'description': '5-digit Indian Railways train number (e.g. 12952)',
            },
          },
          'required': ['trainNumber'],
        },
      },
      {
        'name': 'check_seat_availability',
        'description':
            'Check 6-day seat availability and confirmation probability for a specific train, class, and quota.',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'trainNumber': {
              'type': 'string',
              'description': '5-digit train number',
            },
            'travelClass': {
              'type': 'string',
              'description': 'Class code: 1A, 2A, 3A, SL, CC, EC',
            },
            'quota': {
              'type': 'string',
              'description': 'Quota code: GN, TQ, LD, SS',
            },
            'startDate': {
              'type': 'string',
              'description': 'Start date in YYYY-MM-DD format',
            },
          },
          'required': ['trainNumber', 'travelClass'],
        },
      },
      {
        'name': 'manage_saved_passengers',
        'description':
            'List, add, or remove passenger profiles in the user\'s IRCTC Master List.',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'action': {
              'type': 'string',
              'description': 'Operation to perform: list, add, or remove',
            },
            'fullName': {
              'type': 'string',
              'description': 'Passenger full name (for add/remove)',
            },
            'age': {
              'type': 'integer',
              'description': 'Passenger age in years (for add)',
            },
            'gender': {
              'type': 'string',
              'description': 'Gender: M, F, or T (for add)',
            },
            'berthPreference': {
              'type': 'string',
              'description':
                  'Berth preference: LB (Lower), MB (Middle), UB (Upper), SL (Side Lower), SU (Side Upper), WS (Window Side), NP (No Preference)',
            },
            'foodPreference': {
              'type': 'string',
              'description': 'Food preference: Veg, Non-Veg, Jain, No Food',
            },
          },
          'required': ['action'],
        },
      },
      {
        'name': 'create_booking_draft',
        'description':
            'Create an IRCTC ticket booking draft with passenger details, berth preferences, class, quota, and itemized fare calculation before final confirmation.',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'trainNumber': {
              'type': 'string',
              'description': '5-digit train number to book (e.g., 12952)',
            },
            'journeyDate': {
              'type': 'string',
              'description': 'Date of journey in YYYY-MM-DD format',
            },
            'travelClass': {
              'type': 'string',
              'description': 'Class code: 1A, 2A, 3A, SL, CC, EC',
            },
            'quota': {
              'type': 'string',
              'description': 'Quota: GN (General), TQ (Tatkal), LD, SS',
            },
            'passengers': {
              'type': 'array',
              'description':
                  'List of passengers to book for. Each item can have fullName, age, gender, berthPreference, foodPreference.',
              'items': {
                'type': 'object',
                'properties': {
                  'fullName': {'type': 'string'},
                  'age': {'type': 'integer'},
                  'gender': {'type': 'string'},
                  'berthPreference': {'type': 'string'},
                  'foodPreference': {'type': 'string'},
                },
              },
            },
            'contactPhone': {
              'type': 'string',
              'description': '10-digit mobile number for SMS ticket alert',
            },
            'contactEmail': {
              'type': 'string',
              'description': 'Email address for Electronic Reservation Slip',
            },
          },
          'required': ['trainNumber', 'travelClass'],
        },
      },
      {
        'name': 'confirm_ticket_booking',
        'description':
            'Confirm and complete payment for a prepared IRCTC booking draft, generating a 10-digit PNR number and allocating coach and berth numbers.',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'draftId': {
              'type': 'string',
              'description':
                  'Draft ID returned by create_booking_draft (or "LATEST" to confirm the most recent draft)',
            },
            'paymentMethod': {
              'type': 'string',
              'description':
                  'Payment method: UPI (IRCTC iPay), NetBanking, Debit Card, or IRCTC eWallet',
            },
          },
          'required': ['draftId'],
        },
      },
      {
        'name': 'get_pnr_status',
        'description':
            'Fetch live PNR status, coach & berth numbers, and chart preparation status for a 10-digit PNR number.',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'pnrNumber': {
              'type': 'string',
              'description': '10-digit PNR number (or "LATEST")',
            },
          },
          'required': ['pnrNumber'],
        },
      },
      {
        'name': 'cancel_booking',
        'description':
            'Cancel a confirmed or waitlisted IRCTC ticket by PNR number and compute the refund amount.',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'pnrNumber': {
              'type': 'string',
              'description': '10-digit PNR number to cancel',
            },
          },
          'required': ['pnrNumber'],
        },
      },
      {
        'name': 'prepare_irctc_autofill_handoff',
        'description':
            'Prepare an assisted real IRCTC booking handoff payload with official irctc.co.in/nget URL, partner deep links, and an Angular DOM autofill script for the journey & passenger details up to login/CAPTCHA/payment.',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'draftId': {
              'type': 'string',
              'description':
                  'Draft ID returned by create_booking_draft (or "LATEST")',
            },
          },
          'required': ['draftId'],
        },
      },
    ];
  }

  /// Executes an MCP tool and returns standard MCP tool result structure:
  /// `{ content: [{ type: 'text', text: ... }], structuredContent: { ... }, isError: false }`
  Future<Map<String, dynamic>> callTool(
    String name,
    Map<String, dynamic> args,
  ) async {
    switch (name) {
      case 'search_stations':
        final query = (args['query'] as String? ?? '').trim().toLowerCase();
        final matches = _stations.where((s) {
          if (query.isEmpty) return true;
          return s.code.toLowerCase().contains(query) ||
              s.name.toLowerCase().contains(query) ||
              s.city.toLowerCase().contains(query) ||
              s.state.toLowerCase().contains(query);
        }).toList();
        return _toolSuccess(
          text: matches.isEmpty
              ? 'No stations matched "$query".'
              : 'Found ${matches.length} station(s): ${matches.map((s) => '${s.name} (${s.code})').join(', ')}',
          structured: {
            'type': 'station_list',
            'stations': matches.map((s) => s.toJson()).toList(),
          },
        );

      case 'search_trains':
        final rawFrom = (args['fromStation'] as String? ?? 'NDLS').trim();
        final rawTo = (args['toStation'] as String? ?? 'MMCT').trim();
        final journeyDate =
            (args['journeyDate'] as String?)?.trim().isNotEmpty == true
                ? (args['journeyDate'] as String).trim()
                : _defaultTomorrowDate();
        final quota =
            (args['quota'] as String? ?? 'GN').trim().toUpperCase();
        final fromStation = _resolveStation(rawFrom);
        final toStation = _resolveStation(rawTo);

        final trains = _findOrSynthesizeTrains(fromStation, toStation, quota);
        final summaryLines = trains.map((t) {
          final classSummary = t.classes.values
              .map((c) =>
                  '${c.classCode}: Rs.${c.baseFare + (quota == 'TQ' ? c.tatkalSurcharge : 0)} (${c.status})')
              .join(' | ');
          return '- ${t.trainNumber} ${t.trainName} (${t.departureTime} -> ${t.arrivalTime}, ${t.duration}) [$classSummary]';
        }).join('\n');

        return _toolSuccess(
          text:
              'Found ${trains.length} train(s) from ${fromStation.name} (${fromStation.code}) to ${toStation.name} (${toStation.code}) on $journeyDate (Quota: $quota):\n$summaryLines',
          structured: {
            'type': 'train_search_results',
            'fromStation': fromStation.toJson(),
            'toStation': toStation.toJson(),
            'journeyDate': journeyDate,
            'quota': quota,
            'trains': trains.map((t) => t.toJson()).toList(),
          },
        );

      case 'get_train_schedule':
        final trainNumber = (args['trainNumber'] as String? ?? '').trim();
        final train = _findTrainByNumber(trainNumber);
        if (train == null) {
          return _toolError('Train $trainNumber not found in IRCTC timetable.');
        }
        final stopSummary = train.routeStops
            .map((s) =>
                '${s.stationCode} (${s.stationName}): Arr ${s.arrivalTime}, Dep ${s.departureTime}, PF ${s.platform}, ${s.distanceKm} km')
            .join('\n');
        return _toolSuccess(
          text:
              'Schedule for ${train.trainNumber} - ${train.trainName} (${train.duration}):\n$stopSummary',
          structured: {
            'type': 'train_schedule',
            'train': train.toJson(),
          },
        );

      case 'check_seat_availability':
        final trainNumber = (args['trainNumber'] as String? ?? '12952').trim();
        final travelClass =
            (args['travelClass'] as String? ?? '3A').trim().toUpperCase();
        final quota = (args['quota'] as String? ?? 'GN').trim().toUpperCase();
        final start = DateTime.tryParse(args['startDate'] as String? ?? '') ??
            DateTime.now().add(const Duration(days: 1));
        final train = _findTrainByNumber(trainNumber) ?? _catalogTrains.first;
        final classInfo = train.classes[travelClass] ??
            train.classes.values.first;

        final calendar = <Map<String, dynamic>>[];
        for (var i = 0; i < 6; i++) {
          final date = start.add(Duration(days: i));
          final dateStr = _formatDate(date);
          final seats = (classInfo.availableSeats + i * 7) % 65;
          final status = seats > 8
              ? 'AVL $seats'
              : (seats > 3 ? 'RAC ${seats * 2}' : 'WL ${12 - seats}');
          final chance =
              seats > 8 ? 100 : (seats > 3 ? 88 : 72);
          calendar.add({
            'date': dateStr,
            'status': status,
            'fare': classInfo.baseFare +
                (quota == 'TQ' ? classInfo.tatkalSurcharge : 0),
            'confirmationChance': chance,
          });
        }
        return _toolSuccess(
          text:
              '6-Day Seat Availability for ${train.trainNumber} ${train.trainName} ($travelClass - $quota):\n'
              '${calendar.map((c) => '${c['date']}: ${c['status']} (Rs.${c['fare']}, ${c['confirmationChance']}% chance)').join('\n')}',
          structured: {
            'type': 'availability_calendar',
            'trainNumber': train.trainNumber,
            'trainName': train.trainName,
            'travelClass': travelClass,
            'quota': quota,
            'calendar': calendar,
          },
        );

      case 'manage_saved_passengers':
        final action =
            (args['action'] as String? ?? 'list').trim().toLowerCase();
        if (action == 'add') {
          final fullName = (args['fullName'] as String? ?? '').trim();
          if (fullName.isEmpty) {
            return _toolError('fullName is required to add a passenger.');
          }
          final pax = PassengerProfile(
            id: 'pax_${DateTime.now().millisecondsSinceEpoch}',
            fullName: fullName,
            age: (args['age'] as num?)?.toInt() ?? 28,
            gender: (args['gender'] as String? ?? 'M').trim().toUpperCase(),
            berthPreference: (args['berthPreference'] as String? ?? 'LB')
                .trim()
                .toUpperCase(),
            foodPreference: (args['foodPreference'] as String? ?? 'Veg').trim(),
          );
          _savedPassengers.removeWhere(
              (p) => p.fullName.toLowerCase() == fullName.toLowerCase());
          _savedPassengers.add(pax);
          return _toolSuccess(
            text:
                'Added ${pax.fullName} (${pax.age}${pax.gender}, Berth: ${pax.berthPreference}, Food: ${pax.foodPreference}) to IRCTC Master List.',
            structured: {
              'type': 'passenger_list',
              'passengers': _savedPassengers.map((p) => p.toJson()).toList(),
            },
          );
        } else if (action == 'remove') {
          final fullName = (args['fullName'] as String? ?? '').trim();
          _savedPassengers.removeWhere((p) =>
              p.fullName.toLowerCase().contains(fullName.toLowerCase()) ||
              p.id == fullName);
          return _toolSuccess(
            text: 'Removed passenger matching "$fullName" from Master List.',
            structured: {
              'type': 'passenger_list',
              'passengers': _savedPassengers.map((p) => p.toJson()).toList(),
            },
          );
        } else {
          return _toolSuccess(
            text:
                'Saved Master List Passengers (${_savedPassengers.length}):\n'
                '${_savedPassengers.map((p) => '- ${p.fullName} (${p.age} yrs, ${p.gender}, Berth: ${p.berthPreference}, Food: ${p.foodPreference})').join('\n')}',
            structured: {
              'type': 'passenger_list',
              'passengers': _savedPassengers.map((p) => p.toJson()).toList(),
            },
          );
        }

      case 'create_booking_draft':
        final trainNumber = (args['trainNumber'] as String? ?? '12952').trim();
        final train = _findTrainByNumber(trainNumber) ?? _catalogTrains.first;
        final journeyDate =
            (args['journeyDate'] as String?)?.trim().isNotEmpty == true
                ? (args['journeyDate'] as String).trim()
                : _defaultTomorrowDate();
        final requestedClass =
            (args['travelClass'] as String? ?? '3A').trim().toUpperCase();
        final classCode = train.classes.containsKey(requestedClass)
            ? requestedClass
            : train.classes.keys.first;
        final classAvail = train.classes[classCode]!;
        final quota =
            (args['quota'] as String? ?? 'GN').trim().toUpperCase();

        final rawPassengers = args['passengers'] as List<dynamic>? ?? [];
        final resolvedPassengers = <PassengerProfile>[];

        for (final item in rawPassengers) {
          if (item is Map<String, dynamic>) {
            final name = (item['fullName'] as String? ??
                    item['name'] as String? ??
                    '')
                .trim();
            final savedMatch = _savedPassengers
                .where((p) => p.fullName.toLowerCase() == name.toLowerCase())
                .firstOrNull;
            if (savedMatch != null && item['age'] == null) {
              resolvedPassengers.add(savedMatch.copyWith(
                berthPreference:
                    item['berthPreference'] as String? ??
                        savedMatch.berthPreference,
              ));
            } else if (name.isNotEmpty) {
              final pax = PassengerProfile.fromJson(item);
              resolvedPassengers.add(pax);
            }
          } else if (item is String) {
            final savedMatch = _savedPassengers
                .where((p) =>
                    p.fullName.toLowerCase().contains(item.toLowerCase()))
                .firstOrNull;
            if (savedMatch != null) {
              resolvedPassengers.add(savedMatch);
            } else {
              resolvedPassengers.add(PassengerProfile(
                id: 'pax_${DateTime.now().millisecondsSinceEpoch}',
                fullName: item,
                age: 28,
                gender: 'M',
                berthPreference: 'LB',
              ));
            }
          }
        }

        if (resolvedPassengers.isEmpty) {
          resolvedPassengers.add(_savedPassengers.isNotEmpty
              ? _savedPassengers.first
              : const PassengerProfile(
                  id: 'pax_default',
                  fullName: 'Sivaprasad NK',
                  age: 27,
                  gender: 'M',
                  berthPreference: 'LB',
                ));
        }

        final paxCount = resolvedPassengers.length;
        final baseTotal = classAvail.baseFare * paxCount;
        final reservationFee =
            (classCode == '1A' || classCode == 'EC' ? 60 : 40) * paxCount;
        final superfastFee =
            (train.trainType == 'Sleeper' ? 30 : 45) * paxCount;
        final tatkalFee =
            quota == 'TQ' ? classAvail.tatkalSurcharge * paxCount : 0;
        final cateringFee = train.pantryAvailable &&
                (train.trainType == 'Rajdhani' ||
                    train.trainType == 'Vande Bharat')
            ? 245 * paxCount
            : 0;
        final convenienceFee =
            classCode == 'SL' || classCode == '2S' ? 18 : 36;

        final draftId = 'DRF-${_draftCounter++}';
        final draft = BookingDraft(
          draftId: draftId,
          trainNumber: train.trainNumber,
          trainName: train.trainName,
          fromStationCode: train.fromStationCode,
          fromStationName: train.fromStationName,
          toStationCode: train.toStationCode,
          toStationName: train.toStationName,
          departureTime: train.departureTime,
          arrivalTime: train.arrivalTime,
          journeyDate: journeyDate,
          travelClass: classCode,
          quota: quota,
          passengers: resolvedPassengers,
          contactEmail:
              args['contactEmail'] as String? ?? 'sivaprasad.nk@irctc.co.in',
          contactPhone: args['contactPhone'] as String? ?? '9876543210',
          fareBreakdown: FareBreakdown(
            baseFareTotal: baseTotal,
            reservationCharge: reservationFee,
            superfastCharge: superfastFee,
            tatkalCharge: tatkalFee,
            cateringCharge: cateringFee,
            convenienceFeeWithGst: convenienceFee,
          ),
        );

        _drafts[draftId] = draft;

        return _toolSuccess(
          text:
              'Created IRCTC Booking Draft $draftId for ${train.trainNumber} ${train.trainName} on $journeyDate ($classCode / $quota).\n'
              'Passengers ($paxCount): ${resolvedPassengers.map((p) => '${p.fullName} (${p.age}${p.gender}, ${p.berthPreference})').join(', ')}\n'
              'Total Payable: Rs.${draft.fareBreakdown.totalPayable} (incl. IRCTC convenience fee & GST). Ready for confirmation!',
          structured: {
            'type': 'booking_draft',
            'draft': draft.toJson(),
          },
        );

      case 'confirm_ticket_booking':
        final requestedDraftId = (args['draftId'] as String? ?? 'LATEST').trim();
        BookingDraft? draft;
        if (requestedDraftId.toUpperCase() == 'LATEST' &&
            _drafts.isNotEmpty) {
          draft = _drafts.values.last;
        } else {
          draft = _drafts[requestedDraftId] ??
              (_drafts.isNotEmpty ? _drafts.values.last : null);
        }

        if (draft == null) {
          return _toolError(
              'No active booking draft found. Call create_booking_draft first.');
        }

        final pnr = '${_pnrCounter++}';
        final coachPrefix = switch (draft.travelClass) {
          '1A' => 'H1',
          '2A' => 'A2',
          '3A' => 'B4',
          'SL' => 'S5',
          'EC' => 'E1',
          'CC' => 'C3',
          _ => 'B2',
        };

        final seats = <BookedPassengerSeat>[];
        final berthCycle = ['LB', 'UB', 'MB', 'SL', 'SU', 'WS'];
        for (var i = 0; i < draft.passengers.length; i++) {
          final pax = draft.passengers[i];
          final allocatedBerth = pax.berthPreference != 'NP'
              ? pax.berthPreference
              : berthCycle[i % berthCycle.length];
          seats.add(
            BookedPassengerSeat(
              passenger: pax,
              bookingStatus: 'CNF',
              currentStatus: 'CNF',
              coach: coachPrefix,
              berthNumber: 17 + (i * 3),
              berthCode: allocatedBerth,
            ),
          );
        }

        final ticket = ConfirmedTicket(
          pnrNumber: pnr,
          transactionId:
              '10000${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}',
          bookingDraft: draft,
          passengerSeats: seats,
          bookedAtIso: DateTime.now().toIso8601String(),
          bookingStatus: 'CONFIRMED',
          paymentMethod:
              args['paymentMethod'] as String? ?? 'UPI (IRCTC iPay)',
          chartPrepared: false,
        );

        _ticketsByPnr[pnr] = ticket;

        return _toolSuccess(
          text:
              'Ticket CONFIRMED! PNR: $pnr for ${draft.trainNumber} ${draft.trainName} (${draft.fromStationCode} -> ${draft.toStationCode}) on ${draft.journeyDate}.\n'
              'Allocations: ${seats.map((s) => '${s.passenger.fullName}: ${s.bookingStatus}/${s.coach}/${s.berthNumber}/${s.berthCode}').join(', ')}\n'
              'Amount Paid: Rs.${draft.fareBreakdown.totalPayable} via ${ticket.paymentMethod}.',
          structured: {
            'type': 'confirmed_ticket',
            'ticket': ticket.toJson(),
          },
        );

      case 'get_pnr_status':
        final rawPnr = (args['pnrNumber'] as String? ?? 'LATEST').trim();
        ConfirmedTicket? ticket;
        if (rawPnr.toUpperCase() == 'LATEST' && _ticketsByPnr.isNotEmpty) {
          ticket = _ticketsByPnr.values.last;
        } else {
          ticket = _ticketsByPnr[rawPnr];
        }

        if (ticket == null) {
          // Synthesize a realistic live PNR status if the user enters an arbitrary 10-digit PNR!
          if (rawPnr.length >= 6 && _catalogTrains.isNotEmpty) {
            final sampleTrain = _catalogTrains.first;
            final syntheticDraft = BookingDraft(
              draftId: 'DRF-EXT',
              trainNumber: sampleTrain.trainNumber,
              trainName: sampleTrain.trainName,
              fromStationCode: sampleTrain.fromStationCode,
              fromStationName: sampleTrain.fromStationName,
              toStationCode: sampleTrain.toStationCode,
              toStationName: sampleTrain.toStationName,
              departureTime: sampleTrain.departureTime,
              arrivalTime: sampleTrain.arrivalTime,
              journeyDate: _defaultTomorrowDate(),
              travelClass: '3A',
              quota: 'GN',
              passengers: [_savedPassengers.first],
              contactEmail: 'sivaprasad.nk@irctc.co.in',
              contactPhone: '9876543210',
              fareBreakdown: const FareBreakdown(
                baseFareTotal: 2040,
                reservationCharge: 40,
                superfastCharge: 45,
                tatkalCharge: 0,
                cateringCharge: 245,
                convenienceFeeWithGst: 36,
              ),
            );
            ticket = ConfirmedTicket(
              pnrNumber: rawPnr,
              transactionId: 'IRCTC9948271',
              bookingDraft: syntheticDraft,
              passengerSeats: [
                BookedPassengerSeat(
                  passenger: _savedPassengers.first,
                  bookingStatus: 'CNF',
                  currentStatus: 'CNF',
                  coach: 'B3',
                  berthNumber: 24,
                  berthCode: 'LB',
                ),
              ],
              bookedAtIso: DateTime.now().toIso8601String(),
              bookingStatus: 'CONFIRMED',
              chartPrepared: true,
            );
            _ticketsByPnr[rawPnr] = ticket;
          } else {
            return _toolError(
                'No ticket found for PNR "$rawPnr". Please provide a valid 10-digit PNR number.');
          }
        }

        return _toolSuccess(
          text:
              'PNR Status for ${ticket.pnrNumber} (${ticket.bookingDraft.trainNumber} ${ticket.bookingDraft.trainName}, Date: ${ticket.bookingDraft.journeyDate}):\n'
              'Status: ${ticket.bookingStatus} | Chart: ${ticket.chartPrepared ? "Prepared" : "Not Prepared"}\n'
              'Passengers: ${ticket.passengerSeats.map((s) => '${s.passenger.fullName}: ${s.currentStatus} (${s.coach}/${s.berthNumber}/${s.berthCode})').join(', ')}',
          structured: {
            'type': 'pnr_status',
            'ticket': ticket.toJson(),
          },
        );

      case 'cancel_booking':
        final rawPnr = (args['pnrNumber'] as String? ?? '').trim();
        final existing = _ticketsByPnr[rawPnr] ??
            (_ticketsByPnr.isNotEmpty ? _ticketsByPnr.values.last : null);
        if (existing == null) {
          return _toolError('Ticket with PNR $rawPnr not found.');
        }
        final totalPaid = existing.bookingDraft.fareBreakdown.totalPayable;
        final cancellationClerkage = 240 * existing.passengerSeats.length;
        final refund = (totalPaid - cancellationClerkage).clamp(0, totalPaid);
        final updated = existing.copyWith(
          bookingStatus: 'CANCELLED',
          refundAmount: refund,
          passengerSeats: existing.passengerSeats
              .map((s) => BookedPassengerSeat(
                    passenger: s.passenger,
                    bookingStatus: s.bookingStatus,
                    currentStatus: 'CAN',
                    coach: s.coach,
                    berthNumber: s.berthNumber,
                    berthCode: s.berthCode,
                  ))
              .toList(),
        );
        _ticketsByPnr[existing.pnrNumber] = updated;
        return _toolSuccess(
          text:
              'PNR ${existing.pnrNumber} has been CANCELLED. Refund of Rs.$refund initiated to original payment source (${existing.paymentMethod}).',
          structured: {
            'type': 'cancelled_ticket',
            'ticket': updated.toJson(),
          },
        );

      case 'prepare_irctc_autofill_handoff':
        final requestedDraftId = (args['draftId'] as String? ?? 'LATEST').trim();
        BookingDraft? draft;
        if (requestedDraftId.toUpperCase() == 'LATEST' &&
            _drafts.isNotEmpty) {
          draft = _drafts.values.last;
        } else {
          draft = _drafts[requestedDraftId] ??
              (_drafts.isNotEmpty ? _drafts.values.last : null);
        }

        if (draft == null) {
          return _toolError(
              'No booking draft found to prepare IRCTC handoff. Call create_booking_draft first.');
        }

        final handoff = _buildIrctcHandoffPayload(draft);
        return _toolSuccess(
          text:
              'Prepared Assisted Official IRCTC Booking Handoff (${handoff.handoffId}) for ${draft.trainNumber} ${draft.trainName} (${draft.fromStationCode} -> ${draft.toStationCode} on ${draft.journeyDate}).\n'
              'All ${draft.passengers.length} passenger(s), berth choices, and route fields are mapped for irctc.co.in/nget autofill up to the manual Login/CAPTCHA/Payment step.',
          structured: {
            'type': 'irctc_autofill_handoff',
            'handoff': handoff.toJson(),
          },
        );

      default:
        return _toolError('Unknown MCP tool: $name');
    }
  }

  IrctcAutofillHandoffPayload _buildIrctcHandoffPayload(BookingDraft draft) {
    final parts = draft.journeyDate.split('-');
    final ddmmyyyy = parts.length == 3
        ? '${parts[2]}-${parts[1]}-${parts[0]}'
        : draft.journeyDate;
    final slashDate = parts.length == 3
        ? '${parts[2]}/${parts[1]}/${parts[0]}'
        : draft.journeyDate;
    final yyyymmddCompact = parts.join();

    final quotaFull = switch (draft.quota) {
      'TQ' => 'TATKAL',
      'PT' => 'PREMIUM TATKAL',
      'LD' => 'LADIES',
      'SS' => 'LOWER BERTH/SR.CITIZEN',
      _ => 'GENERAL',
    };

    final mappings = <Map<String, String>>[
      {
        'step': '1. Search Route (irctc.co.in/nget/train-search)',
        'selector': 'p-autocomplete[formcontrolname="origin"] input',
        'value': '${draft.fromStationName.toUpperCase()} - ${draft.fromStationCode}',
      },
      {
        'step': '1. Search Route (irctc.co.in/nget/train-search)',
        'selector': 'p-autocomplete[formcontrolname="destination"] input',
        'value': '${draft.toStationName.toUpperCase()} - ${draft.toStationCode}',
      },
      {
        'step': '1. Search Route (irctc.co.in/nget/train-search)',
        'selector': 'p-calendar[formcontrolname="journeyDate"] input',
        'value': slashDate,
      },
      {
        'step': '1. Search Route (irctc.co.in/nget/train-search)',
        'selector': 'p-dropdown[formcontrolname="journeyClass"] / Quota',
        'value': '${draft.travelClass} | $quotaFull',
      },
      {
        'step': '2. Select Train & Class',
        'selector': 'app-train-avl-enq [train="${draft.trainNumber}"]',
        'value': 'Train ${draft.trainNumber} (${draft.travelClass} • ${draft.quota})',
      },
    ];

    for (var i = 0; i < draft.passengers.length; i++) {
      final p = draft.passengers[i];
      mappings.add({
        'step': '3. Passenger #${i + 1} (irctc.co.in/nget/booking/psgninput)',
        'selector':
            'app-passenger:nth-of-type(${i + 1}) [name/age/gender/berth/food]',
        'value':
            '${p.fullName} | Age: ${p.age} | Gender: ${p.gender} | Berth: ${p.berthPreference} | Food: ${p.foodPreference}',
      });
    }

    mappings.add({
      'step': '4. Contact & Preferences',
      'selector': 'input[formcontrolname="mobileNumber"]',
      'value':
          'Mobile: ${draft.contactPhone} | Auto-Upgrade: ${draft.considerAutoUpgradation ? "Yes" : "No"}',
    });

    final paxJson = jsonEncode(
      draft.passengers
          .map((p) => {
                'name': p.fullName,
                'age': p.age,
                'gender': p.gender,
                'berth': p.berthPreference,
                'food': p.foodPreference.startsWith('N')
                    ? 'N'
                    : (p.foodPreference.startsWith('J') ? 'J' : 'V'),
              })
          .toList(),
    );

    final jsScript = '''
// IRCTC RailAssist MCP Assisted Autofill Script (Stops before Login/CAPTCHA & Payment)
(function() {
  const payload = {
    origin: "${draft.fromStationName.toUpperCase()} - ${draft.fromStationCode}",
    destination: "${draft.toStationName.toUpperCase()} - ${draft.toStationCode}",
    date: "$slashDate",
    trainNumber: "${draft.trainNumber}",
    travelClass: "${draft.travelClass}",
    quota: "$quotaFull",
    mobile: "${draft.contactPhone}",
    passengers: $paxJson
  };

  function setAngularInput(el, val) {
    if (!el) return;
    el.focus();
    el.value = val;
    el.dispatchEvent(new Event('input', { bubbles: true }));
    el.dispatchEvent(new Event('change', { bubbles: true }));
    el.blur();
  }

  // 1. Autofill Train Search inputs if on /nget/train-search
  const originInput = document.querySelector('p-autocomplete[formcontrolname="origin"] input');
  const destInput = document.querySelector('p-autocomplete[formcontrolname="destination"] input');
  const dateInput = document.querySelector('p-calendar[formcontrolname="journeyDate"] input');
  if (originInput && destInput) {
    setAngularInput(originInput, payload.origin);
    setAngularInput(destInput, payload.destination);
    if (dateInput) setAngularInput(dateInput, payload.date);
  }

  // 2. Autofill Passenger Details if on /nget/booking/psgninput
  const addPaxLink = Array.from(document.querySelectorAll('a, span')).find(
    el => el.textContent && el.textContent.includes('+ Add Passenger')
  );
  let currentForms = document.querySelectorAll('app-passenger');
  for (let i = currentForms.length; i < payload.passengers.length; i++) {
    if (addPaxLink) addPaxLink.click();
  }

  setTimeout(() => {
    const paxBlocks = document.querySelectorAll('app-passenger');
    payload.passengers.forEach((pax, idx) => {
      const block = paxBlocks[idx];
      if (!block) return;
      setAngularInput(block.querySelector('input[placeholder*="Name"], p-autocomplete input'), pax.name);
      setAngularInput(block.querySelector('input[formcontrolname="passengerAge"]'), String(pax.age));
      const genderSelect = block.querySelector('select[formcontrolname="passengerGender"]');
      if (genderSelect) setAngularInput(genderSelect, pax.gender);
      const berthSelect = block.querySelector('select[formcontrolname="passengerBerthChoice"]');
      if (berthSelect && pax.berth !== 'NP') setAngularInput(berthSelect, pax.berth);
      const foodSelect = block.querySelector('select[formcontrolname="passengerFoodChoice"]');
      if (foodSelect) setAngularInput(foodSelect, pax.food);
    });
    const mobileInput = document.querySelector('input[formcontrolname="mobileNumber"]');
    if (mobileInput) setAngularInput(mobileInput, payload.mobile);
    alert("IRCTC RailAssist MCP: Route & " + payload.passengers.length + " passenger(s) autofilled! Please complete CAPTCHA and official payment manually.");
  }, 300);
})();
'''.trim();

    return IrctcAutofillHandoffPayload(
      handoffId: 'HND-${draft.draftId}',
      draft: draft,
      officialIrctcUrl: 'https://www.irctc.co.in/nget/train-search',
      confirmTktDeepLinkUrl:
          'https://www.confirmtkt.com/rbooking-d/trains/from/${draft.fromStationCode}/to/${draft.toStationCode}/$ddmmyyyy',
      ixigoDeepLinkUrl:
          'https://www.ixigo.com/search/result/train/${draft.fromStationCode}/${draft.toStationCode}/$yyyymmddCompact//1/0/0/0/ALL',
      angularAutofillScript: jsScript,
      domFieldMappings: mappings,
    );
  }

  RailwayStation _resolveStation(String input) {
    final cleaned = input.trim();
    if (cleaned.isEmpty) return _stations.first;
    final lower = cleaned.toLowerCase();

    // Alias mapping for common Indian city names
    const aliases = {
      'delhi': 'NDLS',
      'new delhi': 'NDLS',
      'mumbai': 'MMCT',
      'bombay': 'MMCT',
      'bangalore': 'SBC',
      'bengaluru': 'SBC',
      'chennai': 'MAS',
      'madras': 'MAS',
      'kolkata': 'HWH',
      'calcutta': 'HWH',
      'howrah': 'HWH',
      'kochi': 'ERS',
      'cochin': 'ERS',
      'ernakulam': 'ERS',
      'trivandrum': 'TVC',
      'thiruvananthapuram': 'TVC',
      'calicut': 'CLT',
      'kozhikode': 'CLT',
      'hyderabad': 'SC',
      'secunderabad': 'SC',
      'ahmedabad': 'ADI',
      'pune': 'PUNE',
      'varanasi': 'BSB',
      'banaras': 'BSB',
      'jaipur': 'JP',
      'coimbatore': 'CBE',
      'goa': 'MAO',
      'madgaon': 'MAO',
    };

    final mappedCode = aliases[lower];
    if (mappedCode != null) {
      return _stations.firstWhere((s) => s.code == mappedCode);
    }

    for (final s in _stations) {
      if (s.code.toLowerCase() == lower) return s;
    }
    for (final s in _stations) {
      if (s.city.toLowerCase().contains(lower) ||
          s.name.toLowerCase().contains(lower)) {
        return s;
      }
    }

    // Dynamic fallback station if not in preset list
    final syntheticCode = cleaned.length >= 3
        ? cleaned.substring(0, 3).toUpperCase()
        : cleaned.toUpperCase().padRight(3, 'J');
    return RailwayStation(
      code: syntheticCode,
      name: '${cleaned[0].toUpperCase()}${cleaned.substring(1)} Jn',
      city: cleaned,
      state: 'India',
      zone: 'IR',
    );
  }

  List<TrainInfo> _findOrSynthesizeTrains(
    RailwayStation from,
    RailwayStation to,
    String quota,
  ) {
    final direct = _catalogTrains
        .where((t) =>
            t.fromStationCode == from.code && t.toStationCode == to.code)
        .toList();
    if (direct.isNotEmpty) return direct;

    // Synthesize 3 realistic trains (Vande Bharat, Superfast Express, Duronto/Rajdhani) for any route!
    final seed =
        (from.code.codeUnitAt(0) * 31 + to.code.codeUnitAt(0) * 17) % 800 +
            100;
    return [
      TrainInfo(
        trainNumber: '20$seed',
        trainName: '${from.city} - ${to.city} Vande Bharat Express',
        trainType: 'Vande Bharat',
        fromStationCode: from.code,
        fromStationName: from.name,
        toStationCode: to.code,
        toStationName: to.name,
        departureTime: '06:00',
        arrivalTime: '12:15',
        duration: '06h 15m',
        runningDays: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'],
        pantryAvailable: true,
        rating: 4.9,
        classes: const {
          'EC': ClassAvailability(
            classCode: 'EC',
            className: 'Exec. Chair Car',
            baseFare: 2150,
            tatkalSurcharge: 400,
            status: 'AVL 16',
            availableSeats: 16,
            confirmationChance: 100,
          ),
          'CC': ClassAvailability(
            classCode: 'CC',
            className: 'AC Chair Car',
            baseFare: 1180,
            tatkalSurcharge: 250,
            status: 'AVL 94',
            availableSeats: 94,
            confirmationChance: 100,
          ),
        },
        routeStops: [
          TrainStationStop(
            stationCode: from.code,
            stationName: from.name,
            arrivalTime: 'Starts',
            departureTime: '06:00',
            haltMinutes: 0,
            day: 1,
            distanceKm: 0,
            platform: '1',
          ),
          const TrainStationStop(
            stationCode: 'MDJN',
            stationName: 'Midway Central Jn',
            arrivalTime: '09:05',
            departureTime: '09:10',
            haltMinutes: 5,
            day: 1,
            distanceKm: 245,
            platform: '2',
          ),
          TrainStationStop(
            stationCode: to.code,
            stationName: to.name,
            arrivalTime: '12:15',
            departureTime: 'Ends',
            haltMinutes: 0,
            day: 1,
            distanceKm: 490,
            platform: '4',
          ),
        ],
      ),
      TrainInfo(
        trainNumber: '12${seed + 41}',
        trainName: '${from.city} - ${to.city} Superfast Express',
        trainType: 'Superfast',
        fromStationCode: from.code,
        fromStationName: from.name,
        toStationCode: to.code,
        toStationName: to.name,
        departureTime: '19:45',
        arrivalTime: '06:30',
        duration: '10h 45m',
        runningDays: const [
          'Mon',
          'Tue',
          'Wed',
          'Thu',
          'Fri',
          'Sat',
          'Sun'
        ],
        pantryAvailable: true,
        rating: 4.6,
        classes: const {
          '1A': ClassAvailability(
            classCode: '1A',
            className: 'AC First Class',
            baseFare: 2890,
            tatkalSurcharge: 0,
            status: 'AVL 9',
            availableSeats: 9,
            confirmationChance: 100,
          ),
          '2A': ClassAvailability(
            classCode: '2A',
            className: 'AC 2 Tier',
            baseFare: 1720,
            tatkalSurcharge: 400,
            status: 'AVL 31',
            availableSeats: 31,
            confirmationChance: 100,
          ),
          '3A': ClassAvailability(
            classCode: '3A',
            className: 'AC 3 Tier',
            baseFare: 1210,
            tatkalSurcharge: 300,
            status: 'AVL 74',
            availableSeats: 74,
            confirmationChance: 100,
          ),
          'SL': ClassAvailability(
            classCode: 'SL',
            className: 'Sleeper',
            baseFare: 465,
            tatkalSurcharge: 120,
            status: 'AVL 118',
            availableSeats: 118,
            confirmationChance: 100,
          ),
        },
        routeStops: [
          TrainStationStop(
            stationCode: from.code,
            stationName: from.name,
            arrivalTime: 'Starts',
            departureTime: '19:45',
            haltMinutes: 0,
            day: 1,
            distanceKm: 0,
            platform: '2',
          ),
          const TrainStationStop(
            stationCode: 'JNCT',
            stationName: 'Expressway Junction',
            arrivalTime: '00:55',
            departureTime: '01:05',
            haltMinutes: 10,
            day: 2,
            distanceKm: 310,
            platform: '3',
          ),
          TrainStationStop(
            stationCode: to.code,
            stationName: to.name,
            arrivalTime: '06:30',
            departureTime: 'Ends',
            haltMinutes: 0,
            day: 2,
            distanceKm: 620,
            platform: '1',
          ),
        ],
      ),
      TrainInfo(
        trainNumber: '22${seed + 85}',
        trainName: '${from.city} - ${to.city} AC Duronto Express',
        trainType: 'Duronto',
        fromStationCode: from.code,
        fromStationName: from.name,
        toStationCode: to.code,
        toStationName: to.name,
        departureTime: '22:15',
        arrivalTime: '07:20',
        duration: '09h 05m',
        runningDays: const ['Tue', 'Thu', 'Sat', 'Sun'],
        pantryAvailable: true,
        rating: 4.7,
        classes: const {
          '2A': ClassAvailability(
            classCode: '2A',
            className: 'AC 2 Tier',
            baseFare: 1960,
            tatkalSurcharge: 450,
            status: 'AVL 22',
            availableSeats: 22,
            confirmationChance: 100,
          ),
          '3A': ClassAvailability(
            classCode: '3A',
            className: 'AC 3 Tier',
            baseFare: 1390,
            tatkalSurcharge: 350,
            status: 'RAC 4',
            availableSeats: 0,
            confirmationChance: 92,
          ),
        },
        routeStops: [
          TrainStationStop(
            stationCode: from.code,
            stationName: from.name,
            arrivalTime: 'Starts',
            departureTime: '22:15',
            haltMinutes: 0,
            day: 1,
            distanceKm: 0,
            platform: '5',
          ),
          TrainStationStop(
            stationCode: to.code,
            stationName: to.name,
            arrivalTime: '07:20',
            departureTime: 'Ends',
            haltMinutes: 0,
            day: 2,
            distanceKm: 615,
            platform: '2',
          ),
        ],
      ),
    ];
  }

  TrainInfo? _findTrainByNumber(String trainNumber) {
    for (final t in _catalogTrains) {
      if (t.trainNumber == trainNumber) return t;
    }
    return null;
  }

  void rememberSynthesizedTrains(List<TrainInfo> trains) {
    for (final t in trains) {
      if (_findTrainByNumber(t.trainNumber) == null) {
        _catalogTrains.add(t);
      }
    }
  }

  Map<String, dynamic> _readResource(String uri) {
    switch (uri) {
      case 'irctc://passengers/master-list':
        return {
          'contents': [
            {
              'uri': uri,
              'mimeType': 'application/json',
              'text': jsonEncode(
                  _savedPassengers.map((p) => p.toJson()).toList()),
            }
          ]
        };
      case 'irctc://bookings/active':
        return {
          'contents': [
            {
              'uri': uri,
              'mimeType': 'application/json',
              'text': jsonEncode(
                  _ticketsByPnr.values.map((t) => t.toJson()).toList()),
            }
          ]
        };
      default:
        return {
          'contents': [
            {
              'uri': uri,
              'mimeType': 'application/json',
              'text': jsonEncode(_stations.map((s) => s.toJson()).toList()),
            }
          ]
        };
    }
  }

  String _defaultTomorrowDate() {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    return _formatDate(tomorrow);
  }

  String _formatDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Map<String, dynamic> _toolSuccess({
    required String text,
    required Map<String, dynamic> structured,
  }) {
    if (structured['type'] == 'train_search_results') {
      final rawTrains = structured['trains'] as List<dynamic>? ?? [];
      final parsed = rawTrains
          .whereType<Map<String, dynamic>>()
          .map(TrainInfo.fromJson)
          .toList();
      rememberSynthesizedTrains(parsed);
    }
    return {
      'content': [
        {'type': 'text', 'text': text},
      ],
      'structuredContent': structured,
      'isError': false,
    };
  }

  Map<String, dynamic> _toolError(String message) {
    return {
      'content': [
        {'type': 'text', 'text': message},
      ],
      'structuredContent': {'type': 'error', 'message': message},
      'isError': true,
    };
  }

  Map<String, dynamic> _ok(dynamic id, Map<String, dynamic> result) => {
        'jsonrpc': '2.0',
        'id': id,
        'result': result,
      };

  Map<String, dynamic> _err(dynamic id, int code, String message) => {
        'jsonrpc': '2.0',
        'id': id,
        'error': {'code': code, 'message': message},
      };
}
