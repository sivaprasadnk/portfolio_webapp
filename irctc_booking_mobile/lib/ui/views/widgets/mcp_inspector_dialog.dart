import 'package:flutter/material.dart';
import 'package:irctc_booking_mobile/data/services/mcp_client_service.dart';
import 'package:irctc_booking_mobile/ui/view_models/irctc_booking_view_model.dart';

class McpInspectorDialog extends StatefulWidget {
  const McpInspectorDialog({
    super.key,
    required this.viewModel,
  });

  final IrctcBookingViewModel viewModel;

  @override
  State<McpInspectorDialog> createState() => _McpInspectorDialogState();
}

class _McpInspectorDialogState extends State<McpInspectorDialog>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late McpTransportMode _transportMode;
  late final TextEditingController _remoteUrlController;
  late final TextEditingController _geminiKeyController;
  late String _geminiModel;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _transportMode = widget.viewModel.mcpClient.transportMode;
    _remoteUrlController = TextEditingController(
      text: widget.viewModel.mcpClient.remoteHttpUrl,
    );
    _geminiKeyController = TextEditingController(
      text: widget.viewModel.chatService.geminiApiKey,
    );
    _geminiModel = widget.viewModel.chatService.geminiModel;
  }

  @override
  void dispose() {
    _tabController.dispose();
    _remoteUrlController.dispose();
    _geminiKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tools = widget.viewModel.mcpClient.embeddedEngine.getToolDefinitions();
    final logs = widget.viewModel.mcpClient.protocolLogs;

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 580),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.hub, color: Color(0xFF3B82F6)),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'MCP Server Inspector & AI Settings',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              TabBar(
                controller: _tabController,
                tabs: [
                  const Tab(text: 'Connection & Gemini'),
                  Tab(text: 'MCP Tools (${tools.length})'),
                  Tab(text: 'JSON-RPC Logs (${logs.length})'),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildConnectionTab(),
                    _buildToolsTab(tools),
                    _buildLogsTab(logs),
                  ],
                ),
              ),
              const Divider(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () {
                      widget.viewModel.configureMcpAndAi(
                        transportMode: _transportMode,
                        remoteUrl: _remoteUrlController.text,
                        geminiApiKey: _geminiKeyController.text,
                        geminiModel: _geminiModel,
                      );
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.save, size: 16),
                    label: const Text('Save Configuration'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConnectionTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'MCP Server Transport Mode',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 8),
          SegmentedButton<McpTransportMode>(
            segments: const [
              ButtonSegment(
                value: McpTransportMode.embeddedInProcess,
                icon: Icon(Icons.memory, size: 16),
                label: Text('Embedded In-Process MCP'),
              ),
              ButtonSegment(
                value: McpTransportMode.httpRemote,
                icon: Icon(Icons.cloud_outlined, size: 16),
                label: Text('External HTTP MCP Server'),
              ),
            ],
            selected: {_transportMode},
            onSelectionChanged: (selection) {
              setState(() {
                _transportMode = selection.first;
              });
            },
          ),
          if (_transportMode == McpTransportMode.httpRemote) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _remoteUrlController,
              decoration: const InputDecoration(
                labelText: 'HTTP JSON-RPC MCP Server Endpoint',
                hintText: 'http://localhost:8765/mcp',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.link),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Tip: Run `dart run bin/irctc_mcp_server.dart --http --port 8765` to launch the standalone HTTP MCP daemon.',
              style: TextStyle(fontSize: 12, color: Colors.amber),
            ),
          ],
          const SizedBox(height: 18),
          const Text(
            'Gemini AI Function Calling Configuration',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 6),
          const Text(
            'Provide a Gemini API key to enable live LLM function-calling over MCP tools. Without a key, the built-in Smart MCP Intent Agent automatically invokes the exact same MCP tools!',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _geminiKeyController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Gemini API Key (Optional)',
              hintText: 'AIzaSy...',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.key),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _geminiModel,
            decoration: const InputDecoration(
              labelText: 'Gemini Model',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.auto_awesome),
            ),
            items: const [
              DropdownMenuItem(
                value: 'gemini-2.5-flash',
                child: Text('Gemini 2.5 Flash (Fast Tool Calling)'),
              ),
              DropdownMenuItem(
                value: 'gemini-2.5-pro',
                child: Text('Gemini 2.5 Pro (Advanced Reasoning)'),
              ),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() => _geminiModel = val);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildToolsTab(List<Map<String, dynamic>> tools) {
    return ListView.separated(
      itemCount: tools.length,
      separatorBuilder: (_, _) => const Divider(height: 12),
      itemBuilder: (context, index) {
        final tool = tools[index];
        final name = tool['name'] as String? ?? '';
        final desc = tool['description'] as String? ?? '';
        final schema =
            tool['inputSchema'] as Map<String, dynamic>? ?? const {};
        final props =
            (schema['properties'] as Map<String, dynamic>? ?? const {})
                .keys
                .join(', ');
        return ListTile(
          dense: true,
          leading: const Icon(Icons.build_circle_outlined,
              color: Color(0xFF3B82F6)),
          title: Text(
            name,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          subtitle: Text('$desc\nParameters: [$props]'),
        );
      },
    );
  }

  Widget _buildLogsTab(List<McpJsonRpcLogEntry> logs) {
    if (logs.isEmpty) {
      return const Center(
        child: Text('No MCP JSON-RPC calls recorded yet.'),
      );
    }
    return ListView.separated(
      itemCount: logs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final entry = logs[index];
        final isReq = entry.direction == 'REQ';
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.black87,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isReq
                  ? const Color(0xFF3B82F6).withValues(alpha: 0.4)
                  : const Color(0xFF10B981).withValues(alpha: 0.4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '[${entry.direction}] ${entry.method} • ${entry.transport}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: isReq
                      ? const Color(0xFF93C5FD)
                      : const Color(0xFF86EFAC),
                ),
              ),
              const SizedBox(height: 4),
              SelectableText(
                entry.payloadJson,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
