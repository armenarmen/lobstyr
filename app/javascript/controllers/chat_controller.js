import { Controller } from "@hotwired/stimulus"
import { createConsumer } from "@rails/actioncable"
import { marked } from "marked"

export default class extends Controller {
  static targets = ["messages", "input", "form", "renameForm", "title"]
  static values = { conversationId: Number }

  connect() {
    this.consumer = createConsumer()
    this.subscription = this.consumer.subscriptions.create(
      { channel: "AgentChannel", conversation_id: this.conversationIdValue },
      {
        received: (data) => this.handleEvent(data),
        connected: () => console.log("Connected to AgentChannel"),
        disconnected: () => console.log("Disconnected from AgentChannel")
      }
    )
    this.currentAssistantEl = null
    this.scrollToBottom()

    // Global function for approval buttons
    window.lobstyrApproval = (toolName, decision, conversationId, btn) => {
      const csrfToken = document.querySelector("meta[name='csrf-token']")?.content
      btn.closest("[data-approval-buttons]").innerHTML = '<p class="text-xs text-gray-400">Processing...</p>'

      fetch("/tool_approvals/respond", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": csrfToken
        },
        body: JSON.stringify({
          tool_name: toolName,
          decision: decision,
          conversation_id: conversationId
        })
      })
    }
  }

  disconnect() {
    if (this.subscription) {
      this.subscription.unsubscribe()
    }
    if (this.consumer) {
      this.consumer.disconnect()
    }
  }

  send(event) {
    event.preventDefault()
    const message = this.inputTarget.value.trim()
    if (!message) return

    this.appendMessage("user", message)
    this.inputTarget.value = ""

    this.subscription.send({ message: message })
  }

  handleEvent(data) {
    switch (data.type) {
      case "user_message":
        // Already shown via optimistic UI
        break
      case "assistant_message":
        this.finalizeAssistantMessage(data.content)
        break
      case "text_delta":
        this.appendDelta(data.text)
        break
      case "tool_call":
        this.appendToolCall(data)
        break
      case "tool_result":
        this.appendToolResult(data)
        break
      case "approval_request":
        this.showApprovalRequest(data)
        break
      case "approval_response":
        this.handleApprovalResponse(data)
        break
      case "error":
        this.appendError(data.message)
        break
    }
  }

  appendMessage(role, content) {
    const wrapper = document.createElement("div")
    wrapper.className = `flex ${role === "user" ? "justify-end" : "justify-start"}`

    const bubble = document.createElement("div")
    bubble.className = `max-w-[80%] rounded-lg px-4 py-2 ${this.roleClasses(role)}`

    const rendered = role === "user" ? this.escapeHtml(content) : this.renderMarkdown(content)
    bubble.innerHTML = `<div class="prose prose-sm dark:prose-invert max-w-none">${rendered}</div>`

    wrapper.appendChild(bubble)
    this.messagesTarget.appendChild(wrapper)
    this.scrollToBottom()
  }

  appendDelta(text) {
    if (!this.currentAssistantEl) {
      const wrapper = document.createElement("div")
      wrapper.className = "flex justify-start"
      const bubble = document.createElement("div")
      bubble.className = "max-w-[80%] rounded-lg px-4 py-2 bg-gray-100 dark:bg-gray-700 text-gray-900 dark:text-white"
      bubble.innerHTML = '<div class="prose prose-sm dark:prose-invert max-w-none"></div>'
      wrapper.appendChild(bubble)
      this.messagesTarget.appendChild(wrapper)
      this.currentAssistantEl = bubble.querySelector(".prose")
    }
    this.currentAssistantEl.textContent += text
    this.scrollToBottom()
  }

  finalizeAssistantMessage(content) {
    if (this.currentAssistantEl) {
      this.currentAssistantEl.innerHTML = this.renderMarkdown(content)
      this.currentAssistantEl = null
    } else {
      this.appendMessage("assistant", content)
    }
    this.scrollToBottom()
  }

  appendToolCall(data) {
    const wrapper = document.createElement("div")
    wrapper.className = "flex justify-start"
    wrapper.innerHTML = `
      <div class="max-w-[80%] rounded-lg px-4 py-2 bg-amber-50 dark:bg-amber-900/20 text-amber-900 dark:text-amber-200 border border-amber-200 dark:border-amber-800 text-xs font-mono">
        <span class="font-semibold">Tool: ${this.escapeHtml(data.name)}</span>
        <pre class="mt-1 whitespace-pre-wrap overflow-x-auto">${this.escapeHtml(JSON.stringify(data.input, null, 2).substring(0, 500))}</pre>
      </div>
    `
    this.messagesTarget.appendChild(wrapper)
    this.scrollToBottom()
  }

  appendToolResult(data) {
    const wrapper = document.createElement("div")
    wrapper.className = "flex justify-start"
    wrapper.innerHTML = `
      <div class="max-w-[80%] rounded-lg px-4 py-2 bg-green-50 dark:bg-green-900/20 text-green-900 dark:text-green-200 border border-green-200 dark:border-green-800 text-xs font-mono">
        <span class="font-semibold">Result: ${this.escapeHtml(data.name)}</span>
        <pre class="mt-1 whitespace-pre-wrap overflow-x-auto">${this.escapeHtml((data.result || "").substring(0, 500))}</pre>
      </div>
    `
    this.messagesTarget.appendChild(wrapper)
    this.scrollToBottom()
  }

  showApprovalRequest(data) {
    const wrapper = document.createElement("div")
    wrapper.className = "flex justify-start"
    const approvalId = `approval-${Date.now()}`
    wrapper.innerHTML = `
      <div class="max-w-[80%] rounded-lg px-4 py-2 bg-yellow-50 dark:bg-yellow-900/20 text-yellow-900 dark:text-yellow-200 border border-yellow-300 dark:border-yellow-700" id="${approvalId}">
        <p class="font-semibold text-sm">Approval needed: ${this.escapeHtml(data.name)}</p>
        <pre class="mt-1 text-xs whitespace-pre-wrap">${this.escapeHtml(JSON.stringify(data.input, null, 2).substring(0, 300))}</pre>
        <div class="flex gap-2 mt-3" data-approval-buttons>
          <button onclick="window.lobstyrApproval('${this.escapeHtml(data.name)}', 'allow', ${this.conversationIdValue}, this)"
                  class="px-3 py-1 bg-green-600 text-white text-xs font-medium rounded hover:bg-green-700">
            Approve
          </button>
          <button onclick="window.lobstyrApproval('${this.escapeHtml(data.name)}', 'deny', ${this.conversationIdValue}, this)"
                  class="px-3 py-1 bg-red-600 text-white text-xs font-medium rounded hover:bg-red-700">
            Deny
          </button>
        </div>
      </div>
    `
    this.messagesTarget.appendChild(wrapper)
    this.scrollToBottom()
  }

  handleApprovalResponse(data) {
    // Remove all approval buttons for this tool
    const buttons = this.messagesTarget.querySelectorAll("[data-approval-buttons]")
    buttons.forEach(el => {
      el.innerHTML = `<p class="text-xs mt-1 ${data.decision === 'allow' ? 'text-green-600 dark:text-green-400' : 'text-red-600 dark:text-red-400'}">
        ${data.decision === 'allow' ? 'Approved — re-running...' : 'Denied'}
      </p>`
    })
  }

  appendError(message) {
    const wrapper = document.createElement("div")
    wrapper.className = "flex justify-start"
    wrapper.innerHTML = `
      <div class="max-w-[80%] rounded-lg px-4 py-2 bg-red-50 dark:bg-red-900/20 text-red-700 dark:text-red-400 border border-red-200 dark:border-red-800 text-sm">
        Error: ${this.escapeHtml(message)}
      </div>
    `
    this.messagesTarget.appendChild(wrapper)
    this.scrollToBottom()
  }

  roleClasses(role) {
    switch (role) {
      case "user": return "bg-indigo-600 text-white"
      case "assistant": return "bg-gray-100 dark:bg-gray-700 text-gray-900 dark:text-white"
      default: return "bg-gray-100 dark:bg-gray-700"
    }
  }

  renderMarkdown(text) {
    if (!text) return ""
    return marked.parse(text, { breaks: true })
  }

  escapeHtml(text) {
    const div = document.createElement("div")
    div.textContent = text || ""
    return div.innerHTML
  }

  toggleRename() {
    if (this.hasRenameFormTarget) {
      this.renameFormTarget.classList.toggle("hidden")
    }
  }

  scrollToBottom() {
    this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
  }
}
