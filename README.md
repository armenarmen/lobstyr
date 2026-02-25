# Lobstyr

A self-hosted, autonomous AI agent platform built on Rails 8. Chat with your agent through the web UI or connect it to Telegram, Slack, and Discord. It reads files, runs shell commands, searches the web, maintains persistent memory across conversations, and proactively checks in on a heartbeat schedule.

**Single-user. Local-first. Model-agnostic.**

## Requirements

- Ruby 3.4.7
- Rails 8.1.2
- SQLite 3 (no Postgres needed)
- Node.js (for Tailwind CSS build)

## Quick Start

```bash
git clone <repo-url> lobstyr && cd lobstyr
bin/setup                    # Install gems, create DB, run migrations, seed
bin/dev                      # Start web server + Tailwind CSS watcher
```

Open `http://localhost:3000` and log in with password **`lobstyr`** (default for development).

### Setting API Keys

Edit your encrypted credentials to add LLM provider keys:

```bash
EDITOR="code --wait" bin/rails credentials:edit
```

Add your keys:

```yaml
anthropic:
  api_key: "sk-ant-..."
openai:
  api_key: "sk-..."
```

At minimum you need one provider configured. Anthropic is the default.

## Running Tests

```bash
bin/rails test               # 83 tests across models, services, and controllers
```

---

## User Guide

### Logging In

Lobstyr is a single-user system. Navigate to any page and you'll be redirected to `/login`. Enter your password and you're in. Sessions last 30 minutes by default.

| Environment | Default Password | Config Location |
|---|---|---|
| Development | `lobstyr` | `config/lobstyr.yml` |
| Test | `test` | `config/lobstyr.yml` |
| Production | Set via credentials | `LOBSTYR_PASSWORD_DIGEST` env var or Rails credentials |

To generate a password hash for production:

```bash
bin/rails runner "puts BCrypt::Password.create('your-password')"
```

---

### Dashboard

**URL:** `/dashboard`

The dashboard shows a snapshot of your agent's activity:

- **Conversations** -- total count across all channels
- **Messages Today** -- messages sent/received today
- **Memories** -- total stored memories
- **Active Skills** -- enabled skills available to the agent

It also shows your agent's current model, autonomy level, and heartbeat status, with a link to settings. The 5 most recent conversations are listed with time-since-last-activity.

---

### Chat (Conversations)

**URL:** `/conversations`

This is the main interface. Real-time messaging powered by Action Cable (WebSocket).

#### Starting a Conversation

Click **New Conversation** on the conversations index. You'll land in an empty chat. Type a message, hit Send (or Enter), and the agent processes your request through its ReAct loop (reason, act, observe, repeat).

#### What You'll See in the Chat

| Element | Appearance | Description |
|---|---|---|
| Your messages | Blue bubbles, right-aligned | Shown immediately (optimistic UI) |
| Agent responses | Gray bubbles, left-aligned | Markdown rendered via marked.js |
| Tool calls | Amber boxes | Shows tool name + input (truncated) |
| Tool results | Green boxes | Shows tool output (truncated) |
| Approval requests | Yellow boxes with buttons | Approve or Deny the tool call |
| Errors | Red boxes | Something went wrong |

Agent responses stream in real-time. Markdown is fully rendered -- code blocks, bold, links, lists, etc.

#### Renaming a Conversation

Click **Rename** in the chat header. An inline form appears -- type a new title, click Save.

#### Deleting a Conversation

Click the delete button (trash icon on the index page, or the red "Delete" link in the chat header). Confirmation required. This permanently removes the conversation and all its messages.

---

### Agent Settings

**URL:** `/agents/<id>/edit` (linked from nav as "Settings")

This is where you configure your agent's personality, models, and behavior.

#### General

- **Name** -- display name for your agent (shown on dashboard and in system context)
- **Autonomy Level** -- controls how tools are handled:
  - **Full** -- all tools auto-approved, no questions asked
  - **Supervised** -- safe tools auto-approved, dangerous ones (shell, file_write, send_message) require in-chat approval
  - **Locked** -- all tools denied

#### Models

Choose which LLM your agent uses. Available models are defined in `config/lobstyr.yml`:

| Key | Provider | Model |
|---|---|---|
| `claude_sonnet` | Anthropic | claude-sonnet-4 |
| `claude_haiku` | Anthropic | claude-haiku-4 |
| `claude_opus` | Anthropic | claude-opus-4 |
| `gpt4o` | OpenAI | gpt-4o |
| `gpt4o_mini` | OpenAI | gpt-4o-mini |
| `ollama_llama` | Ollama | llama3.2 |

- **Primary Model** -- used for conversations. The model router may automatically downgrade simple queries to a cheaper model.
- **Heartbeat Model** -- used for periodic background checks. Use a cheap model here to save costs.

#### Heartbeat

The heartbeat makes your agent proactive. When enabled, it wakes up on a schedule, reviews its checklist, and decides whether to take action.

- **Enable Heartbeat** -- toggle on/off
- **Interval** -- how often to run (in minutes, minimum 5)
- **Heartbeat Instructions** -- markdown checklist the agent evaluates each heartbeat. If nothing needs attention, it responds with `HEARTBEAT_OK` and stays quiet.

Default heartbeat instructions are loaded from `lobstyr/HEARTBEAT.md`.

#### Soul (System Prompt)

The Soul is the agent's personality -- its system prompt. This defines how it thinks, communicates, and behaves. Markdown supported. Default loaded from `lobstyr/SOUL.md`.

---

### Skills

**URL:** `/skills`

Skills are specialized instruction modules that augment the agent. Think of them as loadable expertise packs.

#### How Skills Work

Skills inject extra instructions into the agent's system prompt. They can be:

- **Always-on** -- loaded into every conversation (trigger: `always` or no triggers defined)
- **Heartbeat-only** -- loaded only during periodic heartbeat checks (trigger: `heartbeat`)

#### Built-in Skills (Filesystem)

Located in `lobstyr/skills/`:

| Skill | Trigger | What It Does |
|---|---|---|
| **Web Research** | always | Teaches the agent to use web_search + web_fetch for multi-source research |
| **Daily Briefing** | heartbeat | During heartbeats, prepares a concise daily summary with follow-ups |

#### Creating Custom Skills

1. Click **New Skill**
2. Fill in **Name** (slug auto-generates) and **Instructions** (markdown)
3. Toggle **Enabled**
4. Click Create

Or drop a `SKILL.md` file in `lobstyr/skills/your-skill-name/`:

```markdown
---
name: My Custom Skill
triggers:
  - always
enabled: true
---

Instructions for the agent go here in markdown...
```

No restart needed for database skills. Filesystem skills are loaded on boot.

---

### Memories

**URL:** `/memories`

Memories are the agent's persistent knowledge. Facts, preferences, and context it learns during conversations survive across session resets.

#### How Memories Work

- The agent saves memories using the **memory** tool during conversations
- Memories have optional **categories** (preference, fact, task, note) and **keys** (for upsertable entries)
- When a key is set, saving with the same key updates the existing memory instead of creating a duplicate
- Memories are injected into the system prompt with a token budget (~4000 tokens), newest-accessed first

#### Managing Memories

- **Search** -- type a query in the search box to filter by content or key
- **Edit** -- modify content, category, or key
- **Delete** -- permanently remove a memory

The agent can also search its own memories using the **memory_search** tool (keyword search, optional category filter, returns up to 20 results).

---

### Tool Approvals

**URL:** `/tool_approvals`

Fine-grained control over what the agent is allowed to do.

#### Default Tool Permissions

| Tool | Default | What It Does |
|---|---|---|
| `shell` | ask | Execute shell commands |
| `file_read` | allow | Read file contents |
| `file_write` | ask | Write/create files |
| `web_fetch` | allow | Fetch web page content |
| `web_search` | allow | Search the web (DuckDuckGo) |
| `memory` | allow | Save/update memories |
| `memory_search` | allow | Search memories |
| `send_message` | ask | Send messages via Telegram/Slack/Discord/web |

#### Creating Rules

1. Select a **Tool** from the dropdown
2. Choose **Decision**: Allow, Deny, or Ask
3. Optionally set a **Pattern** (regex) to match specific inputs -- e.g., `git.*` to allow all git commands
4. Add an optional **Reason**
5. Click **Add Rule**

Leave pattern blank to match all uses of that tool.

#### In-Chat Approval

When the agent is in **Supervised** mode and tries to use a restricted tool, you'll see a yellow approval box in the chat with **Approve** and **Deny** buttons:

- **Approve** -- creates a persistent Allow rule for that tool and re-runs the agent's last request
- **Deny** -- creates a Deny rule and tells the agent it was refused

#### Permission Evaluation Order

1. Agent locked? -> deny everything
2. Explicit ToolApproval record matches? -> use that decision
3. Agent full autonomy? -> allow everything
4. Shell command? -> check dangerous patterns and safe command list
5. Supervised mode? -> check tool's default permission
6. Fall through to tool default

#### Shell Safety

Built-in safety checks for shell commands:

- **Always allowed:** `ls`, `cat`, `head`, `tail`, `wc`, `echo`, `date`, `pwd`, `whoami`, `hostname`, `uname`, `which`, `file`, `stat`
- **Always denied:** `rm -rf`, `sudo`, `chmod 777`, `dd if=`, `shutdown`, `reboot`, `mkfs`, and patterns from `config/lobstyr.yml`
- **Everything else:** requires approval in supervised mode

---

### Channels

**URL:** `/channels`

Connect your agent to external messaging platforms.

#### Supported Platforms

##### Telegram

1. Create a bot via [@BotFather](https://t.me/BotFather) on Telegram
2. Copy the bot token
3. In Lobstyr, go to Channels > **+ Telegram**
4. Paste the bot token, set status to Active, click Create
5. Set the Telegram webhook URL to: `https://your-domain.com/webhooks/telegram/<bot_token>`

To set the webhook with curl:
```bash
curl "https://api.telegram.org/bot<TOKEN>/setWebhook?url=https://your-domain.com/webhooks/telegram/<TOKEN>"
```

Optional: add comma-separated **Allowed Chat IDs** to restrict who can message your bot.

##### Slack

1. Create a Slack app at [api.slack.com/apps](https://api.slack.com/apps)
2. Add the `chat:write` bot scope and install to your workspace
3. Copy the **Bot User OAuth Token** (`xoxb-...`) and **Signing Secret**
4. In Lobstyr, go to Channels > **+ Slack**
5. Enter bot token, signing secret, and optional default channel ID
6. In Slack app settings, set the Event Subscriptions Request URL to: `https://your-domain.com/webhooks/slack`
7. Subscribe to `message.channels` and `message.im` events

Lobstyr verifies Slack request signatures using HMAC-SHA256.

##### Discord

1. Create an application at [discord.com/developers](https://discord.com/developers/applications)
2. Create a bot and copy the **Bot Token**, **Application ID**, and **Public Key**
3. In Lobstyr, go to Channels > **+ Discord**
4. Enter all three values and optional default channel ID
5. In Discord app settings, set the Interactions Endpoint URL to: `https://your-domain.com/webhooks/discord`
6. Register a slash command (e.g., `/ask` with a `message` text option)

Lobstyr verifies Discord interaction signatures using Ed25519.

#### Channel Management

Each channel card shows:
- Platform and status (Active/Paused)
- Masked config values (tokens shown as `1234...wxyz`)
- Webhook URL (for Telegram)
- Edit and Delete buttons

Set a channel to **Paused** to temporarily stop processing messages from that platform without deleting the configuration.

---

### Tools Reference

The agent has 8 built-in tools it can use during conversations:

#### shell

Execute commands on the host machine. 30-second timeout. Output truncated to 10,000 characters. Blocked commands and denied paths configured in `config/lobstyr.yml`.

#### file_read

Read file contents. 50KB max. Path must be within `allowed_paths` (defaults to the Rails root).

#### file_write

Write or create files. Creates parent directories automatically. Path validated same as file_read.

#### web_search

Search via DuckDuckGo (no API key required). Returns up to 5 results with title, URL, and snippet.

#### web_fetch

Fetch a URL's content. HTML is converted to plaintext. SSRF protection blocks private/loopback IPs. 15-second timeout. Body truncated to 30,000 characters.

#### memory

Save or update persistent memories. If a `key` is provided and a memory with that key exists, it updates in place. Otherwise creates a new entry.

#### memory_search

Search memories by keyword. Optional category filter. Returns up to 20 matches. Updates `last_accessed_at` on each result.

#### send_message

Send a message via Telegram, Slack, Discord, or web. Requires an active channel for the target platform. Messages are queued for async delivery.

---

### How the Agent Loop Works

When you send a message, here's what happens:

1. Your message is persisted and an `AgentTurnJob` is enqueued
2. The job assembles context: Soul + memories + skills + conversation history + tool schemas
3. The LLM is called with this context
4. If the LLM responds with text -> message is saved and broadcast to you
5. If the LLM wants to use a tool -> permissions are checked -> tool is executed -> result is fed back -> goto step 3
6. This repeats up to 25 iterations (safety limit)

Messages for the same conversation are processed serially (one at a time) via Solid Queue concurrency limits. This prevents race conditions.

### Model Routing

The `ModelRouter` scores message complexity on 4 heuristics:
- Input length > 2000 characters (+1)
- Contains code blocks (+1)
- Conversation has > 20 messages (+1)
- Contains technical keywords like "implement", "refactor", "debug" (+1)

Score >= 3 uses the primary model; lower scores use the cheaper model.

### Context Window Management

When conversation history exceeds ~150K tokens, older messages are summarized by the cheaper model and the summary is prepended to the last 20 messages. The summary is cached on the conversation record.

---

## Configuration Reference

### config/lobstyr.yml

```yaml
shared: &shared
  auth:
    password_digest: "<bcrypt hash>"
    session_expiry: 30                   # minutes

  models:
    claude_sonnet:
      provider: anthropic
      model_id: claude-sonnet-4-20250514
    claude_haiku:
      provider: anthropic
      model_id: claude-haiku-4-20250514
    # ... more models

  providers:
    anthropic:
      api_key: "<from credentials>"
    openai:
      api_key: "<from credentials>"
    ollama:
      base_url: "http://localhost:11434"

  security:
    allowed_paths:
      - "<Rails.root>"
    denied_paths:
      - /etc/shadow
      - /etc/passwd
      - .env
      - config/credentials
      - config/master.key
    blocked_commands:
      - "rm -rf /"
      - mkfs
      - "dd if="
      - shutdown
      - reboot

  defaults:
    primary_model: claude_sonnet
    heartbeat_model: claude_haiku
    heartbeat_interval_minutes: 30
    max_tool_iterations: 25
```

### Background Jobs

Lobstyr uses **Solid Queue** for background processing. In development, jobs run inline. In production with Kamal, set `SOLID_QUEUE_IN_PUMA=true` to run them inside the Puma web process, or use a separate worker:

```yaml
# config/recurring.yml (production)
production:
  heartbeat:
    class: HeartbeatJob
    schedule: every 30 minutes
  memory_consolidation:
    class: MemoryConsolidationJob
    schedule: every 6 hours
```

| Job | Purpose |
|---|---|
| `AgentTurnJob` | Process a user message through the agent loop |
| `HeartbeatJob` | Periodic autonomous check-in |
| `ChannelDeliveryJob` | Send messages to external platforms |
| `MemoryConsolidationJob` | Clean up memories not accessed in 90 days |

---

## Deployment

### Docker (Kamal)

Lobstyr ships with a Dockerfile and `config/deploy.yml` ready for Kamal:

```bash
# First deployment
bin/kamal setup

# Subsequent deployments
bin/kamal deploy

# Useful aliases
bin/kamal console          # Rails console
bin/kamal logs             # Tail logs
bin/kamal shell            # SSH into container
```

Key environment variables:

| Variable | Required | Description |
|---|---|---|
| `RAILS_MASTER_KEY` | Yes | Decrypts `config/credentials.yml.enc` |
| `SOLID_QUEUE_IN_PUMA` | Recommended | Run job processor in web process |
| `LOBSTYR_PASSWORD_DIGEST` | Optional | Override password (bcrypt hash) |

SQLite databases are persisted via a Docker volume (`lobstyr_storage:/rails/storage`). **Back this up.**

### Direct Install (systemd)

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
Environment=RAILS_ENV=production

[Install]
WantedBy=default.target
```

---

## Project Structure

```
lobstyr/
  app/
    adapters/          # Channel adapters (Telegram, Slack, Discord, Web)
    channels/          # Action Cable channels (real-time WebSocket)
    controllers/       # Web UI + webhook endpoints
    helpers/           # View helpers
    javascript/        # Stimulus controllers (chat UI)
    jobs/              # Background jobs (agent loop, heartbeat, delivery)
    models/            # ActiveRecord models (7 tables)
    services/          # Core business logic (agent loop, LLM client, etc.)
    tools/             # Tool implementations (shell, file I/O, web, memory)
    views/             # ERB templates
  config/
    lobstyr.yml        # Main configuration (models, security, auth)
    recurring.yml      # Scheduled job definitions
    deploy.yml         # Kamal deployment config
  lobstyr/
    SOUL.md            # Default agent personality
    HEARTBEAT.md       # Default heartbeat checklist
    skills/            # Filesystem-based skills (auto-loaded)
  test/                # Minitest suite (83 tests)
```

## License

Private.
