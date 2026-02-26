import Foundation

// MARK: - Chat View Model

@MainActor
@Observable
final class ChatViewModel {
    // MARK: - State

    var messages: [ChatMessage] = []
    var inputText: String = ""
    var selectedSessionKey: String?
    var isStreaming: Bool = false
    var currentRunId: String?
    var error: String?

    // Streaming state
    private var streamingMessage: ChatMessage?
    private var activeToolCalls: [String: Int] = [:] // toolId -> index in toolCalls
    private var thinkingContent: String = ""

    // MARK: - Private

    private let gateway = GatewayClient.shared

    // MARK: - Actions

    func loadHistory() async {
        guard let sessionKey = selectedSessionKey else { return }

        error = nil

        do {
            let params: [String: Any] = [
                "sessionKey": sessionKey,
                "limit": 100
            ]

            let response = try await gateway.request(method: "chat.history", params: params)

            if response.ok, let payload = response.payload {
                // Parse messages from response
                if let messagesArray = payload.dictionaryValue?["messages"] as? [[String: Any]] {
                    let data = try JSONSerialization.data(withJSONObject: messagesArray)
                    do {
                        let chatMessages = try JSONDecoder().decode([ChatMessageData].self, from: data)
                        messages = chatMessages.map { ChatMessage.from(data: $0) }
                    } catch {
                        // Log the first message to diagnose parsing failures
                        if let first = messagesArray.first {
                            print("[Chat] Failed to decode messages: \(error)")
                            print("[Chat] First message keys: \(first.keys.sorted())")
                            print("[Chat] First message sample: \(String(describing: first).prefix(500))")
                        }
                        throw error
                    }
                } else {
                    print("[Chat] payload.dictionaryValue keys: \(payload.dictionaryValue?.keys.sorted() ?? [])")
                    print("[Chat] messages type: \(type(of: payload.dictionaryValue?["messages"] ?? "nil"))")
                }
            } else if let err = response.error {
                error = err.message
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    func sendMessage() async {
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let sessionKey = selectedSessionKey else { return }

        inputText = ""
        error = nil

        // Add user message immediately
        let userMessage = ChatMessage(
            role: .user,
            content: text
        )
        messages.append(userMessage)

        // Start streaming
        isStreaming = true
        let idempotencyKey = UUID().uuidString

        do {
            let params: [String: Any] = [
                "sessionKey": sessionKey,
                "message": text,
                "idempotencyKey": idempotencyKey
            ]

            let response = try await gateway.request(method: "chat.send", params: params)
            print("[Chat] chat.send response: ok=\(response.ok)")

            if response.ok, let payload = response.payload {
                if let runId = payload.dictionaryValue?["runId"] as? String {
                    currentRunId = runId
                    print("[Chat] runId=\(runId), waiting for stream events...")
                }
            } else if let err = response.error {
                error = err.message
                isStreaming = false
            }
        } catch {
            self.error = error.localizedDescription
            isStreaming = false
        }
    }

    func abortStream() async {
        guard let sessionKey = selectedSessionKey, isStreaming else { return }

        do {
            let params = ChatAbortParams(sessionKey: sessionKey)
            _ = try await gateway.request(method: "chat.abort", params: params)
        } catch {
            print("[Chat] Failed to abort: \(error)")
        }
    }

    func selectSession(_ sessionKey: String) async {
        selectedSessionKey = sessionKey
        messages = []
        await loadHistory()
    }

    // MARK: - Event Handling

    func handleChatEvent(eventName: String, payload: AnyCodable?) {
        print("[Chat] event: \(eventName)")
        guard let eventType = ChatEventType(rawValue: eventName) else {
            print("[Chat] unknown event type: \(eventName)")
            return
        }

        // Filter events to the currently selected session only
        if let payloadSessionKey = payload?.dictionaryValue?["sessionKey"] as? String {
            guard payloadSessionKey == selectedSessionKey else { return }
        }

        switch eventType {
        case .started:
            handleStarted(payload)
        case .delta:
            handleDelta(payload)
        case .toolStart:
            handleToolStart(payload)
        case .toolOutput:
            handleToolOutput(payload)
        case .toolEnd:
            handleToolEnd(payload)
        case .thinking:
            handleThinking(payload)
        case .completed, .final_:
            handleCompleted(payload)
        case .error:
            handleError(payload)
        case .aborted:
            handleAborted()
        }
    }

    private func handleStarted(_ payload: AnyCodable?) {
        // Initialize streaming message
        streamingMessage = ChatMessage(
            role: .assistant,
            content: "",
            isStreaming: true
        )
        if let msg = streamingMessage {
            messages.append(msg)
        }
        thinkingContent = ""
        activeToolCalls = [:]
    }

    private func handleDelta(_ payload: AnyCodable?) {
        guard let content = payload?.dictionaryValue?["content"] as? String else { return }

        if let index = messages.lastIndex(where: { $0.role == .assistant && $0.isStreaming }) {
            messages[index].content += content
        }
    }

    private func handleToolStart(_ payload: AnyCodable?) {
        guard let dict = payload?.dictionaryValue,
              let toolId = dict["toolId"] as? String,
              let toolName = dict["tool"] as? String else { return }

        let toolCall = ToolCall(
            id: toolId,
            tool: toolName,
            input: (dict["input"] as? [String: Any])?.prettyJSON,
            status: .running
        )

        if let index = messages.lastIndex(where: { $0.role == .assistant && $0.isStreaming }) {
            messages[index].toolCalls.append(toolCall)
            activeToolCalls[toolId] = messages[index].toolCalls.count - 1
        }
    }

    private func handleToolOutput(_ payload: AnyCodable?) {
        guard let dict = payload?.dictionaryValue,
              let toolId = dict["toolId"] as? String,
              let output = dict["output"] as? String else { return }

        if let messageIndex = messages.lastIndex(where: { $0.role == .assistant && $0.isStreaming }),
           let toolIndex = activeToolCalls[toolId] {
            messages[messageIndex].toolCalls[toolIndex].output += output
        }
    }

    private func handleToolEnd(_ payload: AnyCodable?) {
        guard let dict = payload?.dictionaryValue,
              let toolId = dict["toolId"] as? String else { return }

        if let messageIndex = messages.lastIndex(where: { $0.role == .assistant && $0.isStreaming }),
           let toolIndex = activeToolCalls[toolId] {
            messages[messageIndex].toolCalls[toolIndex].status = .completed
        }
    }

    private func handleThinking(_ payload: AnyCodable?) {
        guard let content = payload?.dictionaryValue?["content"] as? String else { return }

        thinkingContent += content

        if let index = messages.lastIndex(where: { $0.role == .assistant && $0.isStreaming }) {
            messages[index].thinking = thinkingContent
        }
    }

    private func handleCompleted(_ payload: AnyCodable?) {
        isStreaming = false
        currentRunId = nil

        if let index = messages.lastIndex(where: { $0.role == .assistant && $0.isStreaming }) {
            messages[index].isStreaming = false
        }
    }

    private func handleError(_ payload: AnyCodable?) {
        isStreaming = false
        currentRunId = nil

        if let message = payload?.dictionaryValue?["message"] as? String {
            error = message
        }

        if let index = messages.lastIndex(where: { $0.role == .assistant && $0.isStreaming }) {
            messages[index].isStreaming = false
        }
    }

    private func handleAborted() {
        isStreaming = false
        currentRunId = nil

        if let index = messages.lastIndex(where: { $0.role == .assistant && $0.isStreaming }) {
            messages[index].isStreaming = false
            messages[index].content += "\n\n[Aborted]"
        }
    }
}
