import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:irctc_booking_mobile/domain/models/irctc_models.dart';
import 'package:irctc_booking_mobile/mcp/irctc_mcp_server_engine.dart';

enum McpTransportMode {
  embeddedInProcess,
  httpRemote,
}

class McpJsonRpcLogEntry {
  const McpJsonRpcLogEntry({
    required this.timestamp,
    required this.direction, // 'REQ' or 'RES'
    required this.method,
    required this.payloadJson,
    required this.transport,
  });

  final DateTime timestamp;
  final String direction;
  final String method;
  final String payloadJson;
  final String transport;
}

class McpClientService {
  McpClientService({
    IrctcMcpServerEngine? embeddedEngine,
    http.Client? httpClient,
  })  : _embeddedEngine = embeddedEngine ?? IrctcMcpServerEngine(),
        _httpClient = httpClient ?? http.Client();

  final IrctcMcpServerEngine _embeddedEngine;
  final http.Client _httpClient;

  McpTransportMode _transportMode = McpTransportMode.embeddedInProcess;
  String _remoteHttpUrl = 'http://localhost:8765/mcp';
  int _rpcIdCounter = 1;
  bool _isInitialized = false;
  Map<String, dynamic>? _serverInfo;
  List<Map<String, dynamic>> _cachedTools = [];
  final List<McpJsonRpcLogEntry> _protocolLogs = [];

  IrctcMcpServerEngine get embeddedEngine => _embeddedEngine;
  McpTransportMode get transportMode => _transportMode;
  String get remoteHttpUrl => _remoteHttpUrl;
  bool get isInitialized => _isInitialized;
  Map<String, dynamic>? get serverInfo => _serverInfo;
  List<Map<String, dynamic>> get cachedTools => List.unmodifiable(_cachedTools);
  List<McpJsonRpcLogEntry> get protocolLogs =>
      List.unmodifiable(_protocolLogs.reversed);

  void configureTransport({
    required McpTransportMode mode,
    String? remoteUrl,
  }) {
    _transportMode = mode;
    if (remoteUrl != null && remoteUrl.trim().isNotEmpty) {
      _remoteHttpUrl = remoteUrl.trim();
    }
  }

  /// Performs MCP `initialize` handshake and fetches `tools/list`.
  Future<void> initialize() async {
    final initResponse = await sendRpcRequest(
      'initialize',
      {
        'protocolVersion': '2024-11-05',
        'clientInfo': {
          'name': 'irctc-railassist-flutter-client',
          'version': '1.0.0',
        },
        'capabilities': {},
      },
    );

    final result = initResponse['result'] as Map<String, dynamic>? ?? const {};
    _serverInfo = result['serverInfo'] as Map<String, dynamic>?;
    _isInitialized = true;

    final toolsResponse = await sendRpcRequest('tools/list', const {});
    final toolsResult =
        toolsResponse['result'] as Map<String, dynamic>? ?? const {};
    final rawTools = toolsResult['tools'] as List<dynamic>? ?? const [];
    _cachedTools = rawTools.whereType<Map<String, dynamic>>().toList();
  }

  /// Invokes an MCP tool via `tools/call` and returns a trace + result map.
  Future<McpToolCallTrace> callTool(
    String toolName,
    Map<String, dynamic> arguments,
  ) async {
    if (!_isInitialized) {
      await initialize();
    }

    final sw = Stopwatch()..start();
    final response = await sendRpcRequest('tools/call', {
      'name': toolName,
      'arguments': arguments,
    });
    sw.stop();

    final result = response['result'] as Map<String, dynamic>? ?? const {};
    final isError =
        (result['isError'] as bool? ?? false) || response.containsKey('error');

    return McpToolCallTrace(
      id: 'trace_${DateTime.now().microsecondsSinceEpoch}',
      toolName: toolName,
      arguments: arguments,
      result: result,
      durationMs: sw.elapsedMilliseconds,
      timestamp: DateTime.now(),
      isError: isError,
    );
  }

  /// Sends a raw JSON-RPC 2.0 request over the active MCP transport.
  Future<Map<String, dynamic>> sendRpcRequest(
    String method,
    Map<String, dynamic> params,
  ) async {
    final rpcId = _rpcIdCounter++;
    final requestPayload = <String, dynamic>{
      'jsonrpc': '2.0',
      'id': rpcId,
      'method': method,
      'params': params,
    };

    final transportLabel =
        _transportMode == McpTransportMode.embeddedInProcess
            ? 'MCP-Embedded'
            : 'MCP-HTTP ($_remoteHttpUrl)';

    _appendLog(
      direction: 'REQ',
      method: method,
      payload: requestPayload,
      transport: transportLabel,
    );

    Map<String, dynamic> responsePayload;
    if (_transportMode == McpTransportMode.httpRemote) {
      try {
        final httpRes = await _httpClient
            .post(
              Uri.parse(_remoteHttpUrl),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(requestPayload),
            )
            .timeout(const Duration(seconds: 6));
        responsePayload =
            jsonDecode(httpRes.body) as Map<String, dynamic>;
      } catch (e) {
        // Fallback to embedded MCP engine so the user never hits a dead-end
        responsePayload =
            await _embeddedEngine.handleJsonRpc(requestPayload);
      }
    } else {
      responsePayload = await _embeddedEngine.handleJsonRpc(requestPayload);
    }

    _appendLog(
      direction: 'RES',
      method: method,
      payload: responsePayload,
      transport: transportLabel,
    );

    return responsePayload;
  }

  void clearLogs() {
    _protocolLogs.clear();
  }

  void _appendLog({
    required String direction,
    required String method,
    required Map<String, dynamic> payload,
    required String transport,
  }) {
    _protocolLogs.add(
      McpJsonRpcLogEntry(
        timestamp: DateTime.now(),
        direction: direction,
        method: method,
        payloadJson: const JsonEncoder.withIndent('  ').convert(payload),
        transport: transport,
      ),
    );
    if (_protocolLogs.length > 80) {
      _protocolLogs.removeAt(0);
    }
  }
}
