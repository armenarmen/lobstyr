# Build Prompt: "Lobstyr" — A Self-Hosted Rails 8 Autonomous AI Agent Platform

> A barebones, self-hosted recreation of OpenClaw's architecture as a modern Rails 8 application. Full agent autonomy, machine-level access, persistent memory, proactive scheduling, multi-channel messaging, and a modular skill system — all built on Ruby on Rails conventions.

---

## 1. Project Overview

You are building **Lobstyr**, a self-hosted autonomous AI agent platform implemented as a Rails 8 application. It replicates the core architecture of OpenClaw (the open-source autonomous AI agent) but uses Rails idioms: ActiveRecord for persistence (instead of flat Markdown/JSONL files), Solid Queue for background jobs (instead of a Node.js daemon), Action Cable for real-time WebSocket communication (instead of a custom WS control plane), and Turbo/Hotwire for the web UI.

The system is a **single-user, personal AI assistant** that:

- Runs as a persistent background process on a machine you control
- Connects to LLM providers (Anthropic, OpenAI, local via Ollama) and routes intelligently between them
- Executes shell commands, reads/writes files, browses the web, and controls the host machine
- Maintains persistent conversation memory across sessions and channels
- Runs on a configurable heartbeat schedule to proactively perform tasks without being prompted
- Supports multiple messaging channels (web UI built-in, plus Telegram, Slack, Discord via adapters)
- Is extensible through a Markdown-based skill system
- Has a tiered permission system for dangerous operations
- Processes messages serially per-session to avoid race conditions (the "Lane Queue" pattern)

**Tech Stack:**
- Ruby 3.3+ / Rails 8.0+
- SQLite (default, via Solid adapters) — single-user, no Postgres needed
- Solid Queue (background jobs / heartbeat scheduler)
- Solid Cache (LLM response caching / prompt caching)
- Solid Cable (Action Cable adapter for WebSocket)
- Kamal 2 for deployment
- Propshaft for assets
- Importmap or esbuild for JS
- Tailwind CSS
- Turbo + Stimulus for the web UI
- Faraday or ruby-openai gem for LLM API calls

---

## 2. Core Architecture

### 2.1 The Gateway (Rails Server + Solid Queue Workers)

In OpenClaw, the Gateway is a single long-lived Node.js process that multiplexes channels, sessions, the agent loop, model calls, tool execution, and memory persistence. In Lobstyr, this maps to:

| OpenClaw Concept | Lobstyr Rails Equivalent |
|---|---|
| Gateway process | Rails server (Puma) + Solid Queue worker process |
| WebSocket control plane (port 18789) | Action Cable (ws://localhost:3000/cable) |
| Channel adapters (Telegram, Slack, etc.) | `Channel::Base` adapter classes + inbound webhook controllers |
| Agent loop (LLM call → tool exec → repeat) | `AgentLoop` service object, invoked by `AgentTurnJob` |
| Lane Queue (serial per-session) | Solid Queue with `queue_as` per-session + concurrency limits |
| Session transcripts (JSONL files) | `Message` model (ActiveRecord, append-only per conversation) |
| SOUL.md | `Agent#soul` text column (editable in UI, loaded as system prompt) |
| HEARTBEAT.md | `Agent#heartbeat_instructions` text column + `HeartbeatJob` recurring job |
| SKILL.md files | `Skill` model with `instructions` text column + filesystem skills in `lobstyr/skills/` |
| MEMORY.md | `Memory` model (key-value pairs + free-form notes, injected into context) |
| openclaw.json config | `Agent` model attributes + `Rails.application.config.lobstyr` |
| Permission allowlist | `ToolApproval` model (command pattern, approved/denied, persistent) |

### 2.2 Data Model

```ruby
# db/schema.rb (conceptual)

# An Agent is a configured AI personality with its own soul, skills, and memory.
# Single-user systems typically have one agent, but multi-agent routing is supported.
create_table :agents do |t|
  t.string :name, null: false, default: "Lobstyr"
  t.text :soul                          # The SOUL.md equivalent — system prompt / personality
  t.text :heartbeat_instructions        # The HEARTBEAT.md equivalent — proactive task checklist
  t.integer :heartbeat_interval_minutes, default: 30
  t.boolean :heartbeat_enabled, default: true
  t.string :primary_model, default: "claude-sonnet-4-5-20250929"  # Model string for main tasks
  t.string :heartbeat_model, default: "claude-haiku-4-5-20251001" # Cheaper model for heartbeats
  t.jsonb :model_config, default: {}    # Provider keys, fallback chains, temperature, etc.
  t.string :autonomy_level, default: "supervised" # "full", "supervised", "locked"
  t.timestamps
end

# A Conversation is a session — one thread of messages.
# Maps to OpenClaw's session JSONL files.
create_table :conversations do |t|
  t.references :agent, null: false, foreign_key: true
  t.string :session_key, null: false, index: { unique: true }  # e.g., "telegram:12345" or "web:uuid"
  t.string :channel_type, default: "web"  # "web", "telegram", "slack", "discord", "api"
  t.string :channel_identifier             # External chat ID
  t.string :title
  t.text :summary                          # Rolling summary for long conversations
  t.datetime :last_activity_at
  t.timestamps
end

# Messages are append-only conversation entries.
# This is the equivalent of JSONL session lines.
create_table :messages do |t|
  t.references :conversation, null: false, foreign_key: true
  t.string :role, null: false              # "user", "assistant", "system", "tool_result"
  t.text :content                          # Text content or JSON for tool calls/results
  t.jsonb :metadata, default: {}           # Token counts, model used, cost, tool details
  t.timestamps
end

# Skills are modular capability definitions — the SKILL.md equivalent.
create_table :skills do |t|
  t.references :agent, foreign_key: true   # null = global skill available to all agents
  t.string :name, null: false
  t.string :slug, null: false, index: { unique: true }
  t.text :instructions, null: false        # The skill's natural-language instructions
  t.jsonb :metadata, default: {}           # YAML frontmatter equivalent: triggers, tools, etc.
  t.boolean :enabled, default: true
  t.string :source, default: "local"       # "local", "registry", "url"
  t.timestamps
end

# Memory is the agent's persistent knowledge about the user and world.
# Equivalent to MEMORY.md — facts the agent writes down for later.
create_table :memories do |t|
  t.references :agent, null: false, foreign_key: true
  t.string :category, default: "general"   # "user_preference", "fact", "task", "general"
  t.string :key                            # Optional key for structured memories
  t.text :content, null: false             # The actual memory content
  t.datetime :last_accessed_at
  t.timestamps
end

# Tool approvals persist permission decisions.
# Equivalent to OpenClaw's exec-approvals.json + three-tier model.
create_table :tool_approvals do |t|
  t.references :agent, null: false, foreign_key: true
  t.string :tool_name, null: false         # "shell_execute", "file_write", "web_fetch", etc.
  t.string :pattern, null: false           # Command pattern or glob, e.g., "git *", "rm -rf /tmp/*"
  t.string :decision, null: false          # "allow", "deny", "ask"
  t.text :reason                           # Why this was approved/denied
  t.timestamps
end

# Channels represent connected messaging platform configurations.
create_table :channels do |t|
  t.references :agent, null: false, foreign_key: true
  t.string :platform, null: false          # "web", "telegram", "slack", "discord"
  t.string :status, default: "active"      # "active", "paused", "error"
  t.jsonb :config, default: {}             # Platform-specific config (bot tokens, webhook URLs, etc.)
  t.timestamps
end
```

### 2.3 Directory Structure

```
lobstyr/
├── app/
│   ├── channels/                        # Action Cable channels
│   │   └── agent_channel.rb             # Real-time streaming for web UI
│   ├── controllers/
│   │   ├── conversations_controller.rb  # Web UI for chat
│   │   ├── agents_controller.rb         # Agent config (SOUL, heartbeat, model settings)
│   │   ├── skills_controller.rb         # Skill management
│   │   ├── memories_controller.rb       # Memory viewer/editor
│   │   ├── tool_approvals_controller.rb # Permission management
│   │   ├── dashboard_controller.rb      # Main dashboard
│   │   └── webhooks/                    # Inbound webhooks from messaging platforms
│   │       ├── telegram_controller.rb
│   │       ├── slack_controller.rb
│   │       └── discord_controller.rb
│   ├── jobs/
│   │   ├── agent_turn_job.rb            # Core: process one message through the agent loop
│   │   ├── heartbeat_job.rb             # Recurring: proactive task checking
│   │   ├── channel_delivery_job.rb      # Send responses back through channels
│   │   └── memory_consolidation_job.rb  # Periodic: summarize old conversations, prune context
│   ├── models/
│   │   ├── agent.rb
│   │   ├── conversation.rb
│   │   ├── message.rb
│   │   ├── skill.rb
│   │   ├── memory.rb
│   │   ├── tool_approval.rb
│   │   └── channel.rb
│   ├── services/
│   │   ├── agent_loop.rb                # THE CORE: ReAct loop (reason → act → observe → repeat)
│   │   ├── context_assembler.rb         # Build the full prompt: soul + memory + skills + history
│   │   ├── llm_client.rb               # Unified LLM interface (Anthropic, OpenAI, Ollama)
│   │   ├── tool_executor.rb            # Execute tools and return results
│   │   ├── permission_checker.rb       # Check tool approval policies
│   │   ├── skill_loader.rb             # Load and match relevant skills for a message
│   │   ├── memory_manager.rb           # Read/write agent memories
│   │   └── model_router.rb             # Smart routing: cheap model for simple, expensive for complex
│   ├── tools/                           # Tool definitions (OpenClaw tool equivalent)
│   │   ├── base_tool.rb                 # Abstract base with schema + execute interface
│   │   ├── shell_tool.rb               # Run shell commands on the host
│   │   ├── file_read_tool.rb           # Read files from the filesystem
│   │   ├── file_write_tool.rb          # Write/create files
│   │   ├── web_search_tool.rb          # Search the web
│   │   ├── web_fetch_tool.rb           # Fetch a URL's contents
│   │   ├── memory_tool.rb              # Save/retrieve memories
│   │   ├── calendar_tool.rb            # Read/write calendar (optional)
│   │   └── send_message_tool.rb        # Send messages to other channels
│   ├── adapters/                        # Channel adapters (inbound + outbound)
│   │   ├── base_adapter.rb
│   │   ├── web_adapter.rb              # Action Cable web UI
│   │   ├── telegram_adapter.rb
│   │   ├── slack_adapter.rb
│   │   └── discord_adapter.rb
│   └── views/
│       ├── layouts/
│       ├── dashboard/                   # Main dashboard with agent status, recent activity
│       ├── conversations/               # Chat UI (Turbo Frames for streaming)
│       ├── agents/                      # Agent settings (edit SOUL, heartbeat, models)
│       ├── skills/                      # Skill browser and editor
│       └── memories/                    # Memory viewer
├── config/
│   ├── lobstyr.yml                      # Main config (model providers, defaults, security)
│   ├── recurring.yml                    # Solid Queue recurring jobs (heartbeat schedule)
│   └── tools.yml                        # Tool registry and default permission levels
├── lobstyr/
│   ├── skills/                          # Filesystem-based skills (SKILL.md files)
│   │   ├── web_research/
│   │   │   └── SKILL.md
│   │   ├── email_triage/
│   │   │   └── SKILL.md
│   │   └── daily_briefing/
│   │       └── SKILL.md
│   ├── SOUL.md                          # Default soul (can be overridden per-agent in DB)
│   └── HEARTBEAT.md                     # Default heartbeat instructions
└── test/
```

---

## 3. Core Service Objects (The Brain)

### 3.1 The Agent Loop (`app/services/agent_loop.rb`)

This is the heart of the system — the ReAct (Reason → Act → Observe) loop. It is the direct equivalent of OpenClaw's agent turn processing.

```ruby
# app/services/agent_loop.rb
#
# The Agent Loop implements the ReAct pattern:
#   1. Assemble context (soul + memory + skills + conversation history)
#   2. Call the LLM with tools
#   3. If the LLM wants to use a tool → check permissions → execute → feed result back → goto 2
#   4. If the LLM is done (end_turn) → return the final text response
#   5. Persist all messages to the conversation
#
# This loop runs inside AgentTurnJob, which is enqueued per-session serially
# (the "Lane Queue" pattern) to prevent race conditions.
#
class AgentLoop
  MAX_TOOL_ITERATIONS = 25  # Safety limit to prevent infinite loops
  
  attr_reader :agent, :conversation, :user_input

  def initialize(agent:, conversation:, user_input:)
    @agent = agent
    @conversation = conversation
    @user_input = user_input
  end

  def run
    # 1. Persist the user message
    conversation.messages.create!(role: "user", content: user_input)

    # 2. Assemble the full context
    context = ContextAssembler.new(agent: agent, conversation: conversation).assemble
    
    # 3. Run the ReAct loop
    iterations = 0
    loop do
      iterations += 1
      raise "Max tool iterations exceeded" if iterations > MAX_TOOL_ITERATIONS

      # Call the LLM
      response = LlmClient.chat(
        model: agent.primary_model,
        system: context[:system_prompt],
        messages: context[:messages],
        tools: context[:tool_schemas],
        config: agent.model_config
      )

      # Persist the assistant's response
      conversation.messages.create!(
        role: "assistant",
        content: serialize_response(response),
        metadata: { model: agent.primary_model, tokens: response.usage }
      )

      # If the model is done talking, extract and return text
      if response.stop_reason == "end_turn"
        final_text = extract_text(response)
        broadcast_response(final_text)
        return final_text
      end

      # If the model wants to use tools, execute them
      if response.stop_reason == "tool_use"
        tool_results = process_tool_calls(response)
        
        # Persist tool results as a message
        conversation.messages.create!(
          role: "user",  # Tool results go in user role per Anthropic API convention
          content: tool_results.to_json,
          metadata: { type: "tool_results" }
        )

        # Update context with new messages for next iteration
        context[:messages] = conversation.messages_for_llm
      end
    end
  end

  private

  def process_tool_calls(response)
    response.tool_use_blocks.map do |tool_call|
      # Check permissions
      permission = PermissionChecker.new(agent: agent).check(
        tool_name: tool_call.name,
        input: tool_call.input
      )

      result = case permission
               when :allow
                 ToolExecutor.execute(tool_call.name, tool_call.input)
               when :deny
                 { error: "Permission denied. This operation requires approval." }
               when :ask
                 request_user_approval(tool_call)
               end

      # Broadcast tool activity to the web UI in real-time
      broadcast_tool_activity(tool_call, result)

      {
        type: "tool_result",
        tool_use_id: tool_call.id,
        content: result.to_s
      }
    end
  end

  def broadcast_response(text)
    AgentChannel.broadcast_to(
      conversation,
      { type: "assistant_message", content: text }
    )
  end

  def broadcast_tool_activity(tool_call, result)
    AgentChannel.broadcast_to(
      conversation,
      { type: "tool_activity", tool: tool_call.name, input: tool_call.input, result: result }
    )
  end
end
```

### 3.2 Context Assembler (`app/services/context_assembler.rb`)

Assembles the full prompt sent to the LLM on each call. This is where soul, memory, skills, and conversation history are stitched together.

```ruby
# app/services/context_assembler.rb
#
# Builds the complete prompt payload for each LLM call.
# Order matters — this mirrors OpenClaw's context assembly:
#   System prompt = SOUL + active skills + memories + current date/time + tool instructions
#   Messages = conversation history (with context window management)
#   Tools = all available tool schemas
#
class ContextAssembler
  MAX_CONTEXT_TOKENS = 180_000  # Leave headroom below model max

  def initialize(agent:, conversation:)
    @agent = agent
    @conversation = conversation
  end

  def assemble
    {
      system_prompt: build_system_prompt,
      messages: build_messages,
      tool_schemas: build_tool_schemas
    }
  end

  private

  def build_system_prompt
    parts = []

    # 1. The Soul — agent personality and core instructions
    parts << @agent.soul if @agent.soul.present?

    # 2. Current context
    parts << "Current date and time: #{Time.current.strftime('%A, %B %d, %Y at %I:%M %p %Z')}"
    parts << "Hostname: #{`hostname`.strip}"
    parts << "Working directory: #{Dir.pwd}"
    
    # 3. Active memories
    memories = @agent.memories.order(last_accessed_at: :desc).limit(50)
    if memories.any?
      parts << "\n## Your Memories\nThese are facts you've remembered from past interactions:\n"
      memories.group_by(&:category).each do |category, mems|
        parts << "### #{category.titleize}"
        mems.each { |m| parts << "- #{m.content}" }
      end
    end

    # 4. Relevant skills (matched by SkillLoader or always-on)
    active_skills = SkillLoader.new(agent: @agent, conversation: @conversation).load
    active_skills.each do |skill|
      parts << "\n## Skill: #{skill.name}\n#{skill.instructions}"
    end

    # 5. Tool usage instructions
    parts << tool_usage_instructions

    parts.join("\n\n")
  end

  def build_messages
    messages = @conversation.messages_for_llm

    # Context window management: if too long, summarize older messages
    # and keep recent ones intact
    if estimated_tokens(messages) > MAX_CONTEXT_TOKENS
      messages = truncate_with_summary(messages)
    end

    messages
  end

  def build_tool_schemas
    ToolRegistry.enabled_schemas_for(@agent)
  end

  def tool_usage_instructions
    <<~INSTRUCTIONS
      ## Tool Usage
      You have access to tools that let you interact with the host machine and external services.
      Use tools when the user's request requires action beyond conversation.
      Always prefer using tools to accomplish tasks rather than just describing how to do them.
      If a tool call fails or is denied, explain what happened and suggest alternatives.
      
      When saving information you'll need later, use the memory_save tool.
      When executing shell commands, prefer non-destructive operations and confirm before
      making irreversible changes unless the user has indicated full autonomy.
    INSTRUCTIONS
  end
end
```

### 3.3 LLM Client (`app/services/llm_client.rb`)

Unified interface to call any LLM provider. Supports Anthropic, OpenAI, and local models (Ollama / LM Studio) through a single API.

```ruby
# app/services/llm_client.rb
#
# Unified LLM client with:
#   - Provider abstraction (Anthropic, OpenAI, Ollama/local)
#   - Automatic fallback chain with exponential backoff
#   - Response normalization to a common format
#   - Token counting and cost tracking
#   - Streaming support (for real-time web UI updates)
#
class LlmClient
  PROVIDERS = {
    "claude" => LlmClient::Anthropic,
    "gpt" => LlmClient::OpenAi,
    "ollama" => LlmClient::Ollama,
    "local" => LlmClient::OpenAiCompatible  # LM Studio, vLLM, etc.
  }.freeze

  def self.chat(model:, system:, messages:, tools: [], config: {}, stream: false, &block)
    provider = resolve_provider(model)
    
    provider.chat(
      model: model,
      system: system,
      messages: messages,
      tools: tools,
      config: config,
      stream: stream,
      &block
    )
  rescue => e
    # Attempt fallback chain
    fallback_model = config.dig("fallback_chain")&.first
    if fallback_model
      Rails.logger.warn("LLM call failed for #{model}, falling back to #{fallback_model}: #{e.message}")
      retry_config = config.merge("fallback_chain" => config["fallback_chain"][1..])
      chat(model: fallback_model, system:, messages:, tools:, config: retry_config, stream:, &block)
    else
      raise
    end
  end
  
  def self.resolve_provider(model)
    prefix = model.split("-").first
    provider_class = PROVIDERS[prefix] || PROVIDERS["claude"]
    provider_class.new
  end
end
```

### 3.4 Tool System (`app/tools/`)

Every tool follows the same interface: a JSON schema for the LLM + an `execute` method.

```ruby
# app/tools/base_tool.rb
class BaseTool
  def self.tool_name
    raise NotImplementedError
  end

  def self.description
    raise NotImplementedError
  end

  def self.input_schema
    raise NotImplementedError
  end

  # Returns the full schema hash for the LLM tools array
  def self.schema
    {
      name: tool_name,
      description: description,
      input_schema: input_schema
    }
  end

  # The default permission level: "allow", "ask", or "deny"
  def self.default_permission
    "ask"
  end

  def self.execute(input)
    raise NotImplementedError
  end
end

# app/tools/shell_tool.rb
class ShellTool < BaseTool
  TIMEOUT = 30 # seconds
  
  def self.tool_name = "shell_execute"
  def self.description = "Execute a shell command on the host machine. Use for system tasks, file operations, running scripts, installing packages, and any command-line operation."
  def self.default_permission = "ask"  # Always ask by default for shell commands

  def self.input_schema
    {
      type: "object",
      properties: {
        command: { type: "string", description: "The shell command to execute" },
        working_directory: { type: "string", description: "Optional working directory (defaults to home)" }
      },
      required: ["command"]
    }
  end

  def self.execute(input)
    dir = input["working_directory"] || Dir.home
    stdout, stderr, status = Open3.capture3(input["command"], chdir: dir, timeout: TIMEOUT)
    
    output = ""
    output += stdout if stdout.present?
    output += "\nSTDERR: #{stderr}" if stderr.present?
    output += "\nExit code: #{status.exitstatus}"
    output.strip
  rescue Timeout::Error
    "Command timed out after #{TIMEOUT} seconds"
  end
end

# app/tools/file_read_tool.rb
class FileReadTool < BaseTool
  def self.tool_name = "file_read"
  def self.description = "Read the contents of a file from the filesystem."
  def self.default_permission = "allow"

  def self.input_schema
    {
      type: "object",
      properties: {
        path: { type: "string", description: "Absolute or relative file path" },
        max_lines: { type: "integer", description: "Max lines to read (default: all)" }
      },
      required: ["path"]
    }
  end

  def self.execute(input)
    path = File.expand_path(input["path"])
    raise "File not found: #{path}" unless File.exist?(path)
    
    content = File.read(path)
    if input["max_lines"]
      content = content.lines.first(input["max_lines"]).join
    end
    content
  end
end

# app/tools/file_write_tool.rb
class FileWriteTool < BaseTool
  def self.tool_name = "file_write"
  def self.description = "Create or overwrite a file with the given content."
  def self.default_permission = "ask"

  def self.input_schema
    {
      type: "object",
      properties: {
        path: { type: "string", description: "File path to write to" },
        content: { type: "string", description: "Content to write" },
        append: { type: "boolean", description: "If true, append instead of overwrite" }
      },
      required: ["path", "content"]
    }
  end

  def self.execute(input)
    path = File.expand_path(input["path"])
    FileUtils.mkdir_p(File.dirname(path))
    
    mode = input["append"] ? "a" : "w"
    File.open(path, mode) { |f| f.write(input["content"]) }
    "Successfully wrote #{input["content"].length} bytes to #{path}"
  end
end

# app/tools/web_search_tool.rb
class WebSearchTool < BaseTool
  def self.tool_name = "web_search"
  def self.description = "Search the web for current information."
  def self.default_permission = "allow"

  def self.input_schema
    {
      type: "object",
      properties: {
        query: { type: "string", description: "Search query" }
      },
      required: ["query"]
    }
  end

  def self.execute(input)
    # Use a search API — Serper, SearXNG (self-hosted), or Tavily
    # Configure in lobstyr.yml
    SearchProvider.search(input["query"])
  end
end

# app/tools/web_fetch_tool.rb
class WebFetchTool < BaseTool
  def self.tool_name = "web_fetch"
  def self.description = "Fetch the contents of a web page at a given URL."
  def self.default_permission = "allow"

  def self.input_schema
    {
      type: "object",
      properties: {
        url: { type: "string", description: "The URL to fetch" }
      },
      required: ["url"]
    }
  end

  def self.execute(input)
    response = Faraday.get(input["url"])
    # Strip HTML, return readable text (use nokogiri + readability)
    HtmlToText.convert(response.body).truncate(15_000)
  end
end

# app/tools/memory_tool.rb
class MemoryTool < BaseTool
  def self.tool_name = "memory_save"
  def self.description = "Save a piece of information to your persistent memory for later recall. Use this to remember user preferences, important facts, task context, or anything you'll need in future conversations."
  def self.default_permission = "allow"

  def self.input_schema
    {
      type: "object",
      properties: {
        content: { type: "string", description: "The information to remember" },
        category: { type: "string", enum: %w[user_preference fact task general], description: "Category for organization" },
        key: { type: "string", description: "Optional key for later retrieval (e.g., 'user_name', 'project_deadline')" }
      },
      required: ["content"]
    }
  end

  def self.execute(input)
    agent = Agent.current  # Set via Current attributes
    memory = agent.memories.find_or_initialize_by(key: input["key"]) if input["key"]
    memory ||= agent.memories.new
    memory.update!(
      content: input["content"],
      category: input["category"] || "general",
      key: input["key"]
    )
    "Saved to memory: #{input["content"].truncate(100)}"
  end
end

# app/tools/send_message_tool.rb
class SendMessageTool < BaseTool
  def self.tool_name = "send_message"
  def self.description = "Send a message to the user through a specific channel (e.g., send a Telegram message, Slack message, etc.)."
  def self.default_permission = "ask"

  def self.input_schema
    {
      type: "object",
      properties: {
        channel: { type: "string", description: "Channel platform: web, telegram, slack, discord" },
        recipient: { type: "string", description: "Recipient identifier (chat ID, channel ID, etc.)" },
        message: { type: "string", description: "Message text to send" }
      },
      required: ["channel", "message"]
    }
  end

  def self.execute(input)
    adapter = ChannelAdapter.for(input["channel"])
    adapter.send_message(to: input["recipient"], text: input["message"])
    "Message sent via #{input["channel"]}"
  end
end
```

### 3.5 Tool Registry and Permission Checker

```ruby
# app/services/tool_registry.rb
class ToolRegistry
  TOOLS = [
    ShellTool,
    FileReadTool,
    FileWriteTool,
    WebSearchTool,
    WebFetchTool,
    MemoryTool,
    SendMessageTool
    # Add more tools here
  ].freeze

  def self.find(name)
    TOOLS.find { |t| t.tool_name == name }
  end

  def self.enabled_schemas_for(agent)
    TOOLS.map(&:schema)
  end
end

# app/services/tool_executor.rb
class ToolExecutor
  def self.execute(tool_name, input)
    tool = ToolRegistry.find(tool_name)
    raise "Unknown tool: #{tool_name}" unless tool

    Rails.logger.info("[ToolExecutor] #{tool_name}: #{input.to_json.truncate(200)}")
    result = tool.execute(input)
    Rails.logger.info("[ToolExecutor] #{tool_name} result: #{result.to_s.truncate(200)}")
    result
  rescue => e
    Rails.logger.error("[ToolExecutor] #{tool_name} error: #{e.message}")
    "Tool error: #{e.message}"
  end
end

# app/services/permission_checker.rb
#
# Three-tier permission model (mirrors OpenClaw):
#   :allow  — execute immediately, no questions asked
#   :ask    — pause and request user approval (via Action Cable prompt)
#   :deny   — refuse and tell the agent why
#
# Checks in order:
#   1. Explicit ToolApproval records (most specific wins)
#   2. Agent autonomy level (full = allow all, locked = deny all)
#   3. Tool's default permission level
#
class PermissionChecker
  SAFE_COMMANDS = %w[ls cat head tail wc date whoami echo pwd env printenv which].freeze
  DANGEROUS_PATTERNS = [/\brm\s+-rf/, /\bsudo\b/, /\bchmod\b/, /\bcurl.*\|.*sh/, /\bmkfs\b/, /\bdd\b/].freeze

  def initialize(agent:)
    @agent = agent
  end

  def check(tool_name:, input:)
    # Full autonomy mode — allow everything
    return :allow if @agent.autonomy_level == "full"
    
    # Locked mode — deny everything
    return :deny if @agent.autonomy_level == "locked"

    # Check explicit approvals
    approval = find_matching_approval(tool_name, input)
    return approval.decision.to_sym if approval

    # Special handling for shell commands
    if tool_name == "shell_execute"
      return check_shell_safety(input["command"])
    end

    # Fall back to tool's default
    tool = ToolRegistry.find(tool_name)
    tool ? tool.default_permission.to_sym : :ask
  end

  private

  def find_matching_approval(tool_name, input)
    @agent.tool_approvals
      .where(tool_name: tool_name)
      .find { |a| input_matches_pattern?(input, a.pattern) }
  end

  def check_shell_safety(command)
    base_cmd = command.strip.split(/\s+/).first
    return :allow if SAFE_COMMANDS.include?(base_cmd)
    return :deny if DANGEROUS_PATTERNS.any? { |p| command.match?(p) }
    :ask
  end

  def input_matches_pattern?(input, pattern)
    # Support glob-style matching: "git *" matches "git push", "git pull", etc.
    File.fnmatch?(pattern, input.values.join(" "), File::FNM_DOTMATCH)
  rescue
    false
  end
end
```

---

## 4. Background Jobs (The Daemon)

### 4.1 Agent Turn Job (Serial Per-Session)

The "Lane Queue" pattern: messages for the same conversation are processed one at a time, in order. This prevents the race conditions that plague concurrent agent systems.

```ruby
# app/jobs/agent_turn_job.rb
#
# Enqueued whenever a message arrives (from any channel).
# Uses Solid Queue's concurrency controls to ensure serial
# processing per conversation (the Lane Queue pattern).
#
class AgentTurnJob < ApplicationJob
  # This is the key: limit concurrency to 1 per conversation session_key.
  # Solid Queue will hold subsequent jobs until the current one finishes.
  limits_concurrency to: 1, key: ->(agent_id, conversation_id, _user_input) {
    "agent_turn:#{conversation_id}"
  }

  queue_as :agent

  def perform(agent_id, conversation_id, user_input)
    agent = Agent.find(agent_id)
    conversation = Conversation.find(conversation_id)

    AgentLoop.new(
      agent: agent,
      conversation: conversation,
      user_input: user_input
    ).run
  end
end
```

### 4.2 Heartbeat Job (Proactive Agent)

The heartbeat is what makes the agent proactive. Every N minutes, it wakes up, reads its checklist, and decides whether to take action.

```ruby
# app/jobs/heartbeat_job.rb
#
# Recurring job that fires on the agent's heartbeat interval.
# This is the equivalent of OpenClaw's heartbeat daemon.
#
# Configure in config/recurring.yml:
#   heartbeat:
#     class: HeartbeatJob
#     schedule: every 30 minutes
#
class HeartbeatJob < ApplicationJob
  queue_as :heartbeat

  def perform
    Agent.where(heartbeat_enabled: true).find_each do |agent|
      run_heartbeat_for(agent)
    end
  end

  private

  def run_heartbeat_for(agent)
    return unless agent.heartbeat_instructions.present?

    # Create or find the heartbeat conversation for this agent
    conversation = agent.conversations.find_or_create_by!(
      session_key: "heartbeat:#{agent.id}",
      channel_type: "system"
    )

    # The heartbeat prompt asks the agent to evaluate its checklist
    heartbeat_prompt = <<~PROMPT
      [HEARTBEAT CHECK — #{Time.current.strftime('%Y-%m-%d %H:%M %Z')}]
      
      Review your heartbeat checklist below and decide if any items need attention right now.
      If something needs action, take it (use tools as needed) and notify the user.
      If nothing needs attention, respond with exactly: HEARTBEAT_OK
      
      ## Your Heartbeat Checklist:
      #{agent.heartbeat_instructions}
    PROMPT

    result = AgentLoop.new(
      agent: agent,
      conversation: conversation,
      user_input: heartbeat_prompt
    ).run

    # Suppress HEARTBEAT_OK — don't notify the user
    unless result.strip == "HEARTBEAT_OK"
      deliver_heartbeat_notification(agent, result)
    end
  rescue => e
    Rails.logger.error("[Heartbeat] Agent #{agent.id} error: #{e.message}")
  end

  def deliver_heartbeat_notification(agent, message)
    # Deliver to the agent's primary channel
    agent.channels.where(status: "active").find_each do |channel|
      ChannelDeliveryJob.perform_later(channel.id, message)
    end
  end
end
```

```yaml
# config/recurring.yml
heartbeat:
  class: HeartbeatJob
  schedule: every 30 minutes
  
memory_consolidation:
  class: MemoryConsolidationJob
  schedule: every 6 hours
```

---

## 5. Channel Adapters (Multi-Platform Messaging)

### 5.1 Base Adapter

```ruby
# app/adapters/base_adapter.rb
class BaseAdapter
  def initialize(channel)
    @channel = channel
    @agent = channel.agent
  end

  # Receive an inbound message and enqueue an agent turn
  def receive(text:, sender_id:, metadata: {})
    conversation = find_or_create_conversation(sender_id)
    AgentTurnJob.perform_later(@agent.id, conversation.id, text)
  end

  # Send an outbound message through this channel
  def send_message(to:, text:)
    raise NotImplementedError
  end

  private

  def find_or_create_conversation(sender_id)
    session_key = "#{@channel.platform}:#{sender_id}"
    @agent.conversations.find_or_create_by!(session_key: session_key) do |c|
      c.channel_type = @channel.platform
      c.channel_identifier = sender_id
    end
  end
end

# app/adapters/telegram_adapter.rb
class TelegramAdapter < BaseAdapter
  def send_message(to:, text:)
    token = @channel.config["bot_token"]
    Faraday.post("https://api.telegram.org/bot#{token}/sendMessage", {
      chat_id: to,
      text: text,
      parse_mode: "Markdown"
    }.to_json, "Content-Type" => "application/json")
  end
end
```

### 5.2 Webhook Controllers (Inbound)

```ruby
# app/controllers/webhooks/telegram_controller.rb
module Webhooks
  class TelegramController < ApplicationController
    skip_before_action :verify_authenticity_token

    def create
      channel = Channel.find_by!(platform: "telegram", config: { bot_token: params[:token] })
      adapter = TelegramAdapter.new(channel)
      
      message = params.dig(:message, :text)
      sender_id = params.dig(:message, :from, :id).to_s
      
      adapter.receive(text: message, sender_id: sender_id) if message.present?
      
      head :ok
    end
  end
end
```

### 5.3 Web UI Channel (Action Cable)

```ruby
# app/channels/agent_channel.rb
class AgentChannel < ApplicationCable::Channel
  def subscribed
    conversation = Conversation.find(params[:conversation_id])
    stream_for conversation
  end

  def receive(data)
    conversation = Conversation.find(params[:conversation_id])
    agent = conversation.agent
    
    AgentTurnJob.perform_later(agent.id, conversation.id, data["message"])
  end
end
```

---

## 6. Skills System

Skills are modular capability definitions. They live as Markdown files on the filesystem and/or as records in the database. The agent dynamically loads relevant skills based on the current conversation context.

### 6.1 Skill Format (SKILL.md)

```markdown
---
name: Email Triage
slug: email-triage
triggers:
  - email
  - inbox
  - mail
  - triage
tools_required:
  - shell_execute
  - web_fetch
---

# Email Triage Skill

You are helping the user manage their email inbox.

## Approach
1. When asked to check email, use the shell to run the configured email CLI tool
2. Categorize messages as: urgent, action-required, informational, or deletable
3. Present a summary grouped by category
4. Ask before taking any destructive action (archive, delete)

## Rules
- Never delete emails without explicit confirmation
- Flag anything from the user's VIP contacts list (check memories for this)
- Summarize long email threads rather than showing the full content
```

### 6.2 Skill Loader

```ruby
# app/services/skill_loader.rb
#
# Loads relevant skills for a conversation.
# Skills can be:
#   1. Always-on (no triggers defined — always included)
#   2. Trigger-matched (included when conversation content matches trigger keywords)
#   3. Explicitly requested (user says "use the email triage skill")
#
class SkillLoader
  def initialize(agent:, conversation:)
    @agent = agent
    @conversation = conversation
  end

  def load
    skills = []
    
    # Always-on skills (no triggers)
    skills += db_skills.where("metadata->>'triggers' IS NULL OR metadata->>'triggers' = '[]'")
    
    # Trigger-matched skills
    recent_text = @conversation.messages.last(5).map(&:content).join(" ").downcase
    db_skills.where.not("metadata->>'triggers' IS NULL").find_each do |skill|
      triggers = skill.metadata["triggers"] || []
      if triggers.any? { |t| recent_text.include?(t.downcase) }
        skills << skill
      end
    end

    # Filesystem skills (from lobstyr/skills/)
    skills += load_filesystem_skills

    skills.uniq(&:slug)
  end

  private

  def db_skills
    Skill.where(agent: @agent, enabled: true).or(Skill.where(agent: nil, enabled: true))
  end

  def load_filesystem_skills
    skills_dir = Rails.root.join("lobstyr", "skills")
    return [] unless skills_dir.exist?

    Dir.glob(skills_dir.join("*/SKILL.md")).filter_map do |path|
      parse_skill_file(path)
    end
  end

  def parse_skill_file(path)
    content = File.read(path)
    # Parse YAML frontmatter + markdown body
    if content =~ /\A---\n(.+?)\n---\n(.*)/m
      frontmatter = YAML.safe_load($1)
      body = $2
      Skill.new(
        name: frontmatter["name"],
        slug: frontmatter["slug"],
        instructions: body,
        metadata: frontmatter,
        source: "filesystem"
      )
    end
  end
end
```

---

## 7. Web UI (Turbo + Stimulus)

The web UI is the built-in channel — a chat interface with real-time streaming, tool activity visibility, and agent configuration panels.

### 7.1 Key Views

**Dashboard** (`app/views/dashboard/show.html.erb`):
- Agent status (online/offline, last heartbeat, model in use)
- Recent conversations across all channels
- Quick stats (messages today, tools used, cost estimate)
- Active skills list

**Chat** (`app/views/conversations/show.html.erb`):
- Full chat interface with Turbo Frames for streaming responses
- Tool activity sidebar (shows tool calls in real-time as they happen)
- Tool approval prompts (when agent needs permission, show an inline approve/deny button)
- Message input with file upload support

**Agent Settings** (`app/views/agents/edit.html.erb`):
- SOUL editor (rich text / Markdown editor for the personality prompt)
- Heartbeat editor (checklist / Markdown editor for proactive tasks)
- Model configuration (primary model, heartbeat model, fallback chain)
- Autonomy level toggle (full / supervised / locked)
- Channel management (connect/disconnect Telegram, Slack, etc.)

**Skills** (`app/views/skills/index.html.erb`):
- List of installed skills with enable/disable toggles
- Skill editor (edit instructions in Markdown)
- Install from URL or registry

**Memory** (`app/views/memories/index.html.erb`):
- Browseable/searchable list of everything the agent remembers
- Edit or delete individual memories
- Memory categories with filtering

### 7.2 Chat Interface (Stimulus Controller)

```javascript
// app/javascript/controllers/chat_controller.js
import { Controller } from "@hotwired/stimulus"
import { createConsumer } from "@rails/actioncable"

export default class extends Controller {
  static targets = ["messages", "input", "toolActivity"]
  static values = { conversationId: Number }

  connect() {
    this.channel = createConsumer().subscriptions.create(
      { channel: "AgentChannel", conversation_id: this.conversationIdValue },
      {
        received: (data) => this.handleMessage(data),
      }
    )
  }

  send() {
    const message = this.inputTarget.value.trim()
    if (!message) return

    this.appendMessage("user", message)
    this.channel.send({ message })
    this.inputTarget.value = ""
    this.showTypingIndicator()
  }

  handleMessage(data) {
    switch (data.type) {
      case "assistant_message":
        this.hideTypingIndicator()
        this.appendMessage("assistant", data.content)
        break
      case "tool_activity":
        this.appendToolActivity(data)
        break
      case "approval_request":
        this.showApprovalPrompt(data)
        break
    }
  }

  appendMessage(role, content) {
    const div = document.createElement("div")
    div.className = `message message--${role}`
    div.innerHTML = this.renderMarkdown(content)
    this.messagesTarget.appendChild(div)
    this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
  }

  appendToolActivity(data) {
    const div = document.createElement("div")
    div.className = "tool-activity"
    div.innerHTML = `
      <span class="tool-name">${data.tool}</span>
      <pre class="tool-input">${JSON.stringify(data.input, null, 2)}</pre>
    `
    this.toolActivityTarget.appendChild(div)
  }
}
```

---

## 8. Security & Authentication

### 8.1 Single-User Auth

Lobstyr is a single-user, self-hosted system. Authentication uses a simple token or password:

```ruby
# config/lobstyr.yml
auth:
  method: password  # "password", "token", or "none" (local-only)
  password_digest: <%= BCrypt::Password.create(ENV["LOBSTYR_PASSWORD"]) %>
  
# Or for API access:
  api_token: <%= ENV["LOBSTYR_API_TOKEN"] %>
```

```ruby
# app/controllers/application_controller.rb
class ApplicationController < ActionController::Base
  before_action :authenticate!

  private

  def authenticate!
    return if Rails.configuration.lobstyr.dig(:auth, :method) == "none"
    
    unless session[:authenticated]
      redirect_to login_path
    end
  end
end
```

### 8.2 Security Defaults

```ruby
# config/lobstyr.yml
security:
  # Bind to localhost only by default — no public exposure
  bind: "127.0.0.1"
  
  # Default tool permission level
  default_tool_permission: "ask"
  
  # Commands that are ALWAYS blocked regardless of approvals
  blocked_commands:
    - "rm -rf /"
    - "mkfs"
    - "dd if=/dev/zero"
    - "> /dev/sda"
  
  # Rate limits for the agent loop (prevent runaway costs)
  max_tool_iterations_per_turn: 25
  max_messages_per_minute: 10
  max_daily_cost_usd: 50.00
  
  # Workspace sandbox (optional — restrict file access to these paths)
  allowed_paths:
    - "~/"
    - "/tmp/"
  
  denied_paths:
    - "/etc/shadow"
    - "/etc/passwd"
    - "~/.ssh/id_*"
```

---

## 9. Configuration

### 9.1 Main Config (`config/lobstyr.yml`)

```yaml
# config/lobstyr.yml
default: &default
  # Model providers
  models:
    anthropic:
      api_key: <%= ENV["ANTHROPIC_API_KEY"] %>
    openai:
      api_key: <%= ENV["OPENAI_API_KEY"] %>
    ollama:
      base_url: "http://localhost:11434"
    local:
      base_url: "http://localhost:1234/v1"  # LM Studio, vLLM, etc.

  # Default agent settings
  agent:
    primary_model: "claude-sonnet-4-5-20250929"
    heartbeat_model: "claude-haiku-4-5-20251001"
    fallback_chain:
      - "claude-haiku-4-5-20251001"
      - "gpt-4o-mini"
    heartbeat_interval: 30  # minutes
    autonomy_level: "supervised"

  # Search provider for web_search tool
  search:
    provider: "searxng"  # "searxng", "serper", "tavily"
    base_url: "http://localhost:8080"  # For self-hosted SearXNG

  # Security (see Section 8)
  security:
    bind: "127.0.0.1"
    default_tool_permission: "ask"

development:
  <<: *default

production:
  <<: *default
```

### 9.2 Solid Queue Recurring Jobs (`config/recurring.yml`)

```yaml
# config/recurring.yml
heartbeat:
  class: HeartbeatJob
  schedule: every 30 minutes
  
memory_consolidation:
  class: MemoryConsolidationJob
  schedule: every 6 hours

cost_tracker:
  class: CostTrackerJob
  schedule: every 1 hour
```

---

## 10. Deployment

### 10.1 Single-Machine with Kamal

```yaml
# config/deploy.yml
service: lobstyr
image: lobstyr

servers:
  web:
    hosts:
      - 192.168.1.100  # Your machine's IP or localhost
    cmd: bin/rails server -b 127.0.0.1
  worker:
    hosts:
      - 192.168.1.100
    cmd: bin/jobs  # Solid Queue worker (heartbeat + agent turns)

env:
  secret:
    - ANTHROPIC_API_KEY
    - LOBSTYR_PASSWORD
```

### 10.2 Systemd Service (Direct Install)

```ini
# /etc/systemd/user/lobstyr.service
[Unit]
Description=Lobstyr AI Agent
After=network.target

[Service]
Type=simple
WorkingDirectory=/opt/lobstyr
ExecStart=/bin/bash -lc 'bundle exec rails server -b 127.0.0.1 -p 3000'
Restart=always
RestartSec=5

[Install]
WantedBy=default.target
```

```ini
# /etc/systemd/user/lobstyr-worker.service
[Unit]
Description=Lobstyr Background Worker (Agent Loop + Heartbeat)
After=lobstyr.service

[Service]
Type=simple
WorkingDirectory=/opt/lobstyr
ExecStart=/bin/bash -lc 'bundle exec bin/jobs'
Restart=always
RestartSec=5

[Install]
WantedBy=default.target
```

---

## 11. Setup Commands

```bash
# Create the app
rails new lobstyr --database=sqlite3 --css=tailwind --skip-jbuilder

# Add core gems
bundle add solid_queue solid_cache solid_cable
bundle add anthropic              # Anthropic Ruby SDK
bundle add ruby-openai            # OpenAI-compatible client (also works with Ollama)
bundle add faraday                # HTTP client for webhooks and web tools
bundle add nokogiri               # HTML parsing for web_fetch tool
bundle add redcarpet              # Markdown rendering for skills and chat
bundle add bcrypt                 # Password auth

# Generate core models
rails generate model Agent name:string soul:text heartbeat_instructions:text \
  heartbeat_interval_minutes:integer heartbeat_enabled:boolean \
  primary_model:string heartbeat_model:string model_config:jsonb \
  autonomy_level:string

rails generate model Conversation agent:references session_key:string \
  channel_type:string channel_identifier:string title:string \
  summary:text last_activity_at:datetime

rails generate model Message conversation:references role:string \
  content:text metadata:jsonb

rails generate model Skill agent:references name:string slug:string \
  instructions:text metadata:jsonb enabled:boolean source:string

rails generate model Memory agent:references category:string key:string \
  content:text last_accessed_at:datetime

rails generate model ToolApproval agent:references tool_name:string \
  pattern:string decision:string reason:text

rails generate model Channel agent:references platform:string \
  status:string config:jsonb

rails db:migrate

# Set up Solid Queue
bin/rails solid_queue:install
bin/rails solid_cache:install
bin/rails solid_cable:install
```

---

## 12. Implementation Priorities

Build in this order:

1. **Agent model + SOUL** — Create the Agent with a soul text field. Seed a default agent.
2. **LLM Client** — Get a basic Anthropic API call working. Send a message, get a response.
3. **Conversations + Messages** — Persistent chat with history. Build the web UI chat interface.
4. **Agent Loop** — The ReAct loop: LLM call → tool detection → execution → loop.
5. **Tool System** — Start with `shell_execute`, `file_read`, `file_write`. Get the loop working end-to-end.
6. **Permission Checker** — Three-tier approval system. Wire up approval prompts in the web UI.
7. **Action Cable streaming** — Real-time message and tool activity streaming to the web UI.
8. **Heartbeat Job** — Solid Queue recurring job. Test with a simple "check the weather" heartbeat.
9. **Skills System** — Filesystem + DB skill loading. Create 2-3 example skills.
10. **Memory System** — Memory tool + context injection. Verify memories persist across conversations.
11. **Channel Adapters** — Telegram adapter first (simplest webhook model), then Slack/Discord.
12. **Model Router** — Smart routing (cheap model for simple queries, expensive for complex).
13. **Context Window Management** — Conversation summarization for long chats.
14. **Dashboard + Settings UI** — Agent config, skill management, memory browser.
15. **Deployment** — Kamal or systemd setup for always-on operation.

---

## 13. Key Architectural Principles

These are the non-negotiable design principles (drawn directly from what makes OpenClaw work):

1. **Serial execution per session.** Never process two messages for the same conversation concurrently. Use Solid Queue's `limits_concurrency` to enforce this. Race conditions in agent systems are the default failure mode, not an edge case.

2. **The agent loop is the core.** Everything else (channels, UI, skills) feeds into or reads from the agent loop. Keep it clean, testable, and decoupled from I/O.

3. **File-based extensibility.** Skills should be readable Markdown files that anyone can write. No compilation, no restart required. Drop a SKILL.md in a folder and it's live.

4. **Local-first data.** All data stays in your SQLite database on your machine. No external dependencies for state. You can back it up, inspect it, migrate it, or delete it.

5. **Model-agnostic.** The LLM is a pluggable dependency. Anthropic, OpenAI, Ollama, or any OpenAI-compatible endpoint. The agent loop doesn't care.

6. **Proactive by default.** The heartbeat is not optional — it's what makes this an *agent* rather than a chatbot. The agent should wake up, check its list, and act without being asked.

7. **Permission before action.** Dangerous operations require approval. The default for shell commands is "ask". The user can grant blanket permissions (glob patterns) or stay in supervised mode.

8. **Assume compromise.** The agent has shell access. Treat every external input (messages, web content, skill files) as potentially adversarial. Validate, sandbox where possible, and log everything.

---

*This prompt defines the complete architecture. Build it incrementally, test each layer, and you'll have a fully autonomous, self-hosted AI agent running on Rails.*
