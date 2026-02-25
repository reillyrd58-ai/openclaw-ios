# OpenClaw iOS App — Build Brief

## Goal
Build a **full-featured native SwiftUI iOS app** for OpenClaw that mirrors the macOS desktop/Control UI experience. This is NOT a simple chat client — it's the full operator dashboard, just on iPhone/iPad.

## What is OpenClaw?
OpenClaw is an AI gateway that connects to Claude/GPT models and routes conversations through multiple channels (WhatsApp, Telegram, Discord, etc.). The gateway runs a WebSocket server that all clients (CLI, macOS app, Control UI browser) connect to.

## Gateway Protocol (WebSocket)

**Transport:** WebSocket, text frames, JSON payloads.

**Port:** Default `18789` (configurable)

**Handshake:**
1. Server sends challenge: `{"type":"event","event":"connect.challenge","payload":{"nonce":"…","ts":1737264000000}}`
2. Client sends connect request:
```json
{
  "type": "req",
  "id": "uuid",
  "method": "connect",
  "params": {
    "minProtocol": 3,
    "maxProtocol": 3,
    "client": {
      "id": "openclaw-ios",
      "version": "1.0.0",
      "platform": "ios",
      "mode": "operator"
    },
    "role": "operator",
    "scopes": ["operator.read", "operator.write", "operator.admin"],
    "caps": [],
    "commands": [],
    "permissions": {},
    "auth": { "token": "stored-gateway-token" },
    "locale": "en-US",
    "userAgent": "openclaw-ios/1.0.0",
    "device": {
      "id": "stable-device-fingerprint",
      "publicKey": "base64-ed25519-pubkey",
      "signature": "base64-signature-of-nonce",
      "signedAt": 1737264000000,
      "nonce": "same-nonce-from-challenge"
    }
  }
}
```
3. Server responds: `{"type":"res","id":"…","ok":true,"payload":{"type":"hello-ok","protocol":3,"policy":{"tickIntervalMs":15000}}}`
4. On first connect from a new device, server may reject with pairing required — user must approve via CLI: `openclaw devices approve <requestId>`. Show a waiting/pending pairing screen.
5. `hello-ok` may include `auth.deviceToken` — persist it to Keychain for future connects.

**Framing:**
- Request: `{type:"req", id:"uuid", method:"string", params:{...}}`
- Response: `{type:"res", id:"uuid", ok:bool, payload:{...}|error:{...}}`
- Event: `{type:"event", event:"string", payload:{...}, seq?:number}`

**Device identity:** Generate a stable Ed25519 keypair on first launch, store in Keychain. Derive device ID from public key fingerprint. Sign the challenge nonce with the private key on each connect.

## Key Gateway Methods

### Chat
- `chat.history` — fetch conversation history
- `chat.send` — send a message (non-blocking, streams via events)
  - params: `{sessionKey, message, idempotencyKey}`
  - returns: `{runId, status: "started"}`
  - streams via `chat` events
- `chat.abort` — abort current run: `{sessionKey}`
- `chat.inject` — inject assistant note (no agent run)

### Sessions  
- `sessions.list` — list all sessions
- `sessions.patch` — patch session (thinking/verbose overrides)

### Channels
- `channels.status` — list channel statuses (WhatsApp, Telegram, Discord, etc.)
- `web.login.*` — QR code / login flows

### System
- `system-presence` — list connected instances
- `status` — gateway status/health
- `health` — health check
- `models.list` — available models

### Config
- `config.get` — read config path
- `config.set` — write config path
- `config.patch` — patch config
- `config.apply` — apply + restart gateway
- `config.schema` — get config JSON schema

### Cron
- `cron.list` — list cron jobs
- `cron.add` — add cron job
- `cron.update` — update cron job
- `cron.delete` — delete cron job
- `cron.run` — run job immediately
- `cron.enable` / `cron.disable` — toggle

### Skills
- `skills.list` or `skills.status` — list skills
- `skills.enable` / `skills.disable` — toggle skill

### Tools
- `tools.catalog` — runtime tool catalog

### Nodes
- `node.list` — list paired nodes

### Exec approvals
- `exec.approval.requested` event — incoming approval request
- `exec.approval.resolve` — approve/deny

### Logs
- `logs.tail` — live log tail

### Updates
- `update.run` — trigger update + restart

## App Architecture

### Tech Stack
- **Language:** Swift 6
- **UI:** SwiftUI (iOS 17+, supports iPhone and iPad)
- **WebSocket:** URLSessionWebSocketTask (native, no dependencies)
- **Crypto:** CryptoKit (Ed25519 for device identity)
- **Storage:** Keychain for secrets (token, device key), UserDefaults for prefs
- **No external dependencies** — pure Swift Package + SwiftUI

### Xcode Project Structure
```
OpenClawiOS/
├── OpenClawiOS.xcodeproj
├── OpenClaw/
│   ├── App/
│   │   ├── OpenClawApp.swift
│   │   └── AppDelegate.swift
│   ├── Gateway/
│   │   ├── GatewayClient.swift       # WebSocket connection + protocol
│   │   ├── GatewayProtocol.swift     # Codable message types
│   │   ├── DeviceIdentity.swift      # Ed25519 keypair + signing
│   │   └── GatewayAuth.swift         # Token/keychain management
│   ├── Models/
│   │   ├── ChatMessage.swift
│   │   ├── Session.swift
│   │   ├── Channel.swift
│   │   ├── CronJob.swift
│   │   ├── Skill.swift
│   │   └── Node.swift
│   ├── ViewModels/
│   │   ├── AppViewModel.swift         # Root state + connection
│   │   ├── ChatViewModel.swift
│   │   ├── SessionsViewModel.swift
│   │   ├── ChannelsViewModel.swift
│   │   ├── CronViewModel.swift
│   │   └── SettingsViewModel.swift
│   ├── Views/
│   │   ├── Root/
│   │   │   ├── ContentView.swift      # Tab bar / sidebar
│   │   │   ├── ConnectView.swift      # Gateway URL + token entry
│   │   │   └── PairingView.swift      # "Waiting for pairing approval"
│   │   ├── Chat/
│   │   │   ├── ChatView.swift
│   │   │   ├── MessageBubble.swift
│   │   │   ├── ToolCallCard.swift     # Live tool output cards
│   │   │   └── ChatInputBar.swift
│   │   ├── Sessions/
│   │   │   ├── SessionsListView.swift
│   │   │   └── SessionDetailView.swift
│   │   ├── Channels/
│   │   │   ├── ChannelsView.swift
│   │   │   └── ChannelDetailView.swift
│   │   ├── Cron/
│   │   │   ├── CronListView.swift
│   │   │   └── CronEditView.swift
│   │   ├── Skills/
│   │   │   └── SkillsView.swift
│   │   ├── Nodes/
│   │   │   └── NodesView.swift
│   │   ├── Config/
│   │   │   ├── ConfigView.swift
│   │   │   └── ConfigEditorView.swift
│   │   ├── Logs/
│   │   │   └── LogsView.swift
│   │   └── Settings/
│   │       └── SettingsView.swift
│   └── Utilities/
│       ├── KeychainHelper.swift
│       └── Extensions.swift
└── Package.swift (or use Xcode project only)
```

## UI Design

### Look & Feel
- **NOT** a WhatsApp/Telegram clone. This is a **power user operator dashboard**.
- Dark mode first (matches the macOS app aesthetic)
- SF Symbols throughout
- Monospace font for logs, config, raw JSON
- Compact, information-dense — not bubbly/casual

### Navigation (iPhone)
- Bottom tab bar with 6 tabs:
  1. 💬 **Chat** — main chat with agent
  2. 📋 **Sessions** — all sessions list
  3. 📡 **Channels** — WhatsApp/Telegram/Discord status
  4. ⚙️ **Config** — config editor + cron + skills
  5. 🔧 **Tools** — nodes, exec approvals, logs
  6. ⚡ **Status** — system status, models, presence

### Navigation (iPad)
- Sidebar + detail view (NavigationSplitView)
- All sections visible in sidebar

### Chat View
- Message list with streaming support (token-by-token append)
- Tool call cards: show tool name + live output as it streams
- Thinking/reasoning expandable block (if enabled)
- Abort button while streaming
- Session switcher at top (dropdown to pick session)
- Input bar: multiline text field + send button
- Markdown rendering (basic: bold, italic, code blocks, inline code)

### Connect / Settings
- Gateway URL input (ws:// or wss://)
- Auth token input (stored in Keychain)
- Connection status indicator (connected/disconnected/pairing)
- Reconnect button

### Channels View
- List of channels with status badge (✅ connected / ❌ disconnected / 🔄 reconnecting)
- Tap to see channel details + config
- WhatsApp/Telegram show QR code if login needed

### Cron Jobs
- List of cron jobs with enabled/disabled toggle
- Pull to refresh
- Tap to edit
- Add button
- Run now button per job
- Last run time + status

### Skills
- List of installed skills with toggle to enable/disable
- Show description

### Config Editor
- Show `openclaw.json` config as formatted JSON
- Raw JSON editor (monospace)
- Apply + Restart gateway button

### Logs
- Live streaming log tail
- Filter/search
- Monospace font

### Status
- Gateway version, uptime
- Connected instances (presence)
- Available models list

## Connection State Machine

```
Disconnected → Connecting → WaitingForChallenge → Authenticating → WaitingForPairing → Connected → Disconnected
```

- Auto-reconnect with exponential backoff (1s, 2s, 4s, 8s, max 30s)
- Show connection status in every view header
- Persist gateway URL + token across launches

## Error Handling
- Show inline error banners (not modal alerts) for non-fatal errors
- Show full error screen for fatal connection failures
- Distinguish: auth failure vs pairing required vs network unreachable

## First Launch Experience
1. Show "Connect to Gateway" screen
2. User enters gateway URL (e.g. `ws://192.168.1.x:18789`) and token
3. App connects, generates device keypair, initiates pairing if needed
4. Show "Waiting for approval — run: `openclaw devices approve <id>`" with the request ID
5. Poll/listen for approval event
6. Once approved, proceed to main UI

## Implementation Notes

### Device Identity (Ed25519)
```swift
import CryptoKit

// Generate once, store in Keychain
let privateKey = Curve25519.Signing.PrivateKey()
let publicKey = privateKey.publicKey

// Sign nonce from challenge
let nonceData = nonce.data(using: .utf8)!
let signature = try privateKey.signature(for: nonceData)
let signatureBase64 = signature.rawRepresentation.base64EncodedString()
let publicKeyBase64 = publicKey.rawRepresentation.base64EncodedString()
```

### WebSocket (URLSession)
```swift
let session = URLSession(configuration: .default)
let task = session.webSocketTask(with: url)
task.resume()
// Send
try await task.send(.string(jsonString))
// Receive loop
func receiveLoop() {
    task.receive { result in
        switch result {
        case .success(let message): // handle
        case .failure(let error): // reconnect
        }
        receiveLoop() // keep looping
    }
}
```

### Request/Response Matching
- Generate UUID for each request `id`
- Keep a `[String: CheckedContinuation]` dictionary
- When a `res` arrives, resume the matching continuation
- Use `async/await` throughout

## What to Build First (Priority Order)
1. Xcode project setup + WebSocket client + auth/pairing
2. Chat view (most important feature)
3. Sessions list
4. Channels status
5. Settings/connect screen
6. Cron jobs
7. Skills
8. Config editor
9. Logs view
10. Status/presence

## Notes
- The Xcode project should build and run on iOS Simulator without errors
- Use `@MainActor` and `ObservableObject` / `@Observable` appropriately  
- Target iOS 17.0+
- Support both light and dark mode (dark preferred)
- No external Swift packages/dependencies — pure CryptoKit + URLSession + SwiftUI
