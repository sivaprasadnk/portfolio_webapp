import 'dart:convert';
import 'dart:io';
import 'package:irctc_booking_mobile/mcp/irctc_mcp_server_engine.dart';

/// Standalone IRCTC MCP Server executable.
///
/// Usage:
/// - Stdio mode (default, for Antigravity / Claude Desktop / Cursor MCP configs):
///   `dart run bin/irctc_mcp_server.dart`
///
/// - HTTP JSON-RPC mode (for mobile/web/desktop HTTP clients):
///   `dart run bin/irctc_mcp_server.dart --http --port 8765`
Future<void> main(List<String> args) async {
  final engine = IrctcMcpServerEngine();
  final isHttp = args.contains('--http');
  final portIndex = args.indexOf('--port');
  final port = (portIndex != -1 && portIndex + 1 < args.length)
      ? int.tryParse(args[portIndex + 1]) ?? 8765
      : 8765;

  if (isHttp) {
    final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
    stderr.writeln(
      '[irctc-railassist-mcp] HTTP JSON-RPC MCP server listening on http://localhost:$port/mcp',
    );
    await for (final HttpRequest req in server) {
      req.response.headers
        ..set('Access-Control-Allow-Origin', '*')
        ..set('Access-Control-Allow-Methods', 'POST, GET, OPTIONS')
        ..set('Access-Control-Allow-Headers', 'Content-Type, Authorization');

      if (req.method == 'OPTIONS') {
        req.response.statusCode = HttpStatus.noContent;
        await req.response.close();
        continue;
      }

      if (req.method == 'GET' && req.uri.path == '/health') {
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode({
          'status': 'ok',
          'server': 'irctc-railassist-mcp',
          'version': '1.0.0',
          'toolsCount': engine.getToolDefinitions().length,
        }));
        await req.response.close();
        continue;
      }

      if (req.method == 'POST') {
        try {
          final body = await utf8.decoder.bind(req).join();
          final decoded = jsonDecode(body) as Map<String, dynamic>;
          final response = await engine.handleJsonRpc(decoded);
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode(response));
        } catch (e) {
          req.response.statusCode = HttpStatus.badRequest;
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode({
            'jsonrpc': '2.0',
            'id': null,
            'error': {'code': -32700, 'message': 'Parse error: $e'},
          }));
        }
        await req.response.close();
        continue;
      }

      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
    }
  } else {
    // Standard MCP stdio mode: newline-delimited JSON-RPC 2.0
    stderr.writeln(
      '[irctc-railassist-mcp] Started in stdio JSON-RPC 2.0 mode.',
    );
    await for (final line
        in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      try {
        final request = jsonDecode(trimmed) as Map<String, dynamic>;
        final response = await engine.handleJsonRpc(request);
        if (request.containsKey('id')) {
          stdout.writeln(jsonEncode(response));
        }
      } catch (e) {
        stdout.writeln(jsonEncode({
          'jsonrpc': '2.0',
          'id': null,
          'error': {'code': -32700, 'message': 'Invalid JSON: $e'},
        }));
      }
    }
  }
}
