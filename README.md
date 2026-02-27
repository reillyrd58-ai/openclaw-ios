# OpenClaw iOS

A native iOS client for [OpenClaw](https://github.com/openclaw/openclaw) — connect to your self-hosted AI gateway from your iPhone or iPad.

## Features

- **Gateway Connection** — Connects to your OpenClaw gateway over WebSocket with Ed25519 device authentication and automatic pairing
- **Chat** — View chat history and send messages to your AI agent sessions
- **Sessions** — Browse and switch between active agent sessions
- **Channels** — View connected chat channels (Telegram, Discord, etc.) and their status
- **Config** — View and edit gateway configuration
- **Cron Jobs** — View and manage scheduled tasks
- **Nodes** — See connected devices and their status
- **Skills** — Browse installed agent skills

## Screenshots

| Chat | Dashboard |
|------|-----------|
| ![Chat](screenshots/chat-tab.png) | ![Dashboard](screenshots/dashboard-tab.png) |

## Requirements

- iOS 18.0+
- Xcode 16+
- A running [OpenClaw](https://github.com/openclaw/openclaw) gateway

## Setup

1. Clone the repo:
   ```bash
   git clone https://github.com/rdreilly58/openclaw-ios.git
   cd openclaw-ios
   ```

2. Open in Xcode:
   ```bash
   open OpenClawiOS.xcodeproj
   ```

3. Build and run on a simulator or device.

4. On first launch, enter your gateway connection details:
   - **URL**: `ws://<your-gateway-ip>:18789` (or `wss://` for TLS)
   - **Token**: Your gateway auth token (run `openclaw config get gateway.auth.token`)

5. The app will connect and auto-pair with your gateway. If manual approval is needed, approve the pairing request via `openclaw` CLI.

## Architecture

```
OpenClaw/
├── App/                    # App entry point, AppDelegate
├── Gateway/                # WebSocket client, protocol models, auth, device identity
│   ├── GatewayClient.swift     # WebSocket connection, challenge/response, request/response
│   ├── GatewayProtocol.swift   # All Codable models for gateway wire protocol
│   ├── GatewayAuth.swift       # Token + URL storage (Keychain + UserDefaults)
│   └── DeviceIdentity.swift    # Ed25519 keypair generation, signing, device ID derivation
├── Models/                 # Domain models (Session, Channel, ChatMessage, etc.)
├── ViewModels/             # ObservableObject view models (chat, sessions, channels, etc.)
├── Views/
│   ├── Root/               # ContentView (bottom TabView navigation), ConnectView, PairingView
│   ├── Chat/               # ChatView, MessageBubble, ChatInputBar, ToolCallCard
│   ├── Sessions/           # SessionsListView, SessionDetailView
│   ├── Channels/           # ChannelsView, ChannelDetailView
│   ├── Config/             # ConfigView, ConfigEditorView
│   ├── Cron/               # CronListView, CronEditView
│   ├── Nodes/              # NodesView
│   ├── Logs/               # LogsView
│   ├── Settings/           # SettingsView
│   └── Skills/             # SkillsView
└── Utilities/              # Keychain helper, extensions
```

### Gateway Protocol

The app communicates with the OpenClaw gateway over WebSocket using a JSON-based request/response protocol:

1. **Challenge** — Gateway sends a `connect.challenge` event with a nonce and timestamp
2. **Connect** — App signs the challenge with its Ed25519 private key and sends a `connect` request with device identity + auth token
3. **Hello-OK** — Gateway verifies the signature, checks the token, and responds with protocol version and capabilities
4. **Request/Response** — All subsequent communication uses `req`/`res` message pairs with unique IDs

Device keys are stored in the iOS Keychain. On first connection, the gateway auto-pairs the device (or prompts for manual approval depending on gateway config).

## Building from CLI

```bash
# List available simulators
xcrun simctl list devices available

# Build for simulator
xcodebuild -project OpenClawiOS.xcodeproj \
  -scheme OpenClaw \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  build

# Install and launch on booted simulator
xcrun simctl install booted build/Build/Products/Debug-iphonesimulator/OpenClaw.app
xcrun simctl launch booted com.openclaw.ios
```

## Status

**Work in progress.** Core gateway connection and chat functionality are working. Active areas:

- [x] Gateway WebSocket connection with device auth
- [x] Automatic device pairing
- [x] Chat history loading (Anthropic content blocks format)
- [x] Session listing and switching
- [x] Channel status display
- [x] System presence display
- [ ] Sending messages and streaming responses
- [ ] Push notifications
- [ ] Background connection management
- [ ] Real device testing

## License

MIT
