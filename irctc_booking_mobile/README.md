# IRCTC RailAssist AI (`irctc_booking_mobile`)

Conversational Indian Railways (IRCTC) train search, passenger master-list management, and assisted ticket booking app powered by the **Model Context Protocol (MCP)** and **Gemini Function Calling**.

## Key Features
- **Custom IRCTC MCP Server (`irctc-railassist-mcp`)**:
  - Implements JSON-RPC 2.0 MCP specification (`initialize`, `tools/list`, `tools/call`, `resources/list`, `resources/read`, `prompts/list`).
  - Runs **in-process** out of the box on Android, iOS, Web, and Desktop, or as a **standalone MCP Server** over `stdio` or `HTTP` (`bin/irctc_mcp_server.dart`).
- **9 Registered IRCTC MCP Tools**:
  1. `search_stations` — Search Indian Railway stations by city name or station code (`NDLS`, `MMCT`, `MAS`, `SBC`, `ERS`, `TVC`, `HWH`, etc.).
  2. `search_trains` — Search trains between origin and destination for a journey date, class (`1A`, `2A`, `3A`, `SL`, `CC`, `EC`), and quota (`GN`, `TQ` Tatkal, `LD`, `SS`).
  3. `get_train_schedule` — View full station-by-station route timetable, halt durations, platform numbers, and distances.
  4. `check_seat_availability` — 6-day availability matrix & confirmation probability.
  5. `manage_saved_passengers` — List, add, or remove passengers in the IRCTC Master List (Name, Age, Gender, Berth Preference `LB/MB/UB/SL/SU/WS`, Food Preference).
  6. `create_booking_draft` — Prepare an itemized booking draft with passenger manifest and full IRCTC fare breakdown.
  7. `confirm_ticket_booking` — Confirm payment and generate a 10-digit PNR with coach & berth allocations.
  8. `get_pnr_status` — Live PNR status and chart preparation lookup.
  9. `cancel_booking` — Cancel a PNR and compute IRCTC refund amount.
- **Gemini AI + Smart Local MCP Agent**:
  - Add your Gemini API key in the **MCP Server Inspector** (`gemini-2.5-flash` / `gemini-2.5-pro`) for live LLM function calling, or chat immediately using the built-in MCP Intent Agent.

## Running the Flutter App
```bash
cd irctc_booking_mobile
flutter run
```

## Running the Standalone MCP Server
- **Stdio mode** (for Claude Desktop / Antigravity / Cursor MCP configurations):
  ```bash
  dart run bin/irctc_mcp_server.dart
  ```
- **HTTP JSON-RPC mode** (default port `8765`):
  ```bash
  dart run bin/irctc_mcp_server.dart --http --port 8765
  ```
