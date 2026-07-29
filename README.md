# Up Streamer

A centralized log ingestion and monitoring dashboard built with Rails 8.1. Services send logs and server checks via a REST API or webhooks, and the dashboard provides real-time visibility, search, alerts, and system-level metrics.

## Features

### Server (this repo)

- **REST API** — Ingest, list, and retrieve logs and server checks with Bearer token authentication.
- **Dashboard** — System overview with total events, services status, server checks, active alerts, and response times.
- **Explorer** — Full-text search and filter logs by level, service, hostname, error code, and time range.
- **Live Stream** — Real-time log streaming view with severity filtering.
- **Services Management** — Register services, copy access tokens, and regenerate tokens.
- **Self-service API Reference** — Interactive documentation at `/doc`.
- **Server Checks** — Ingest health check results (up/down/degraded) via API or webhook adapters with optional SSL metadata.
- **Pluggable Webhook Adapters** — Choose between **UpTimer** (JWT-signed) or **Generic** (HMAC-SHA256) webhook adapters per endpoint.
- **Server Check Alerts** — Automatic alert creation when services go down/degraded, with dashboard banners and resolution when back up.
- **Alert Rules** — Define conditions (field + operator + value) that trigger alerts from log entries.

### Client Gem (`up-streamer-client`)

- **REST client** — Faraday-based client with configurable retry and timeouts.
- **Rails auto-instrumentation** — Automatically captures every controller action and Active Job via `ActiveSupport::Notifications`.
- **Drop-in logger** — Use `UpStreamer::Logger` as a direct replacement for `Rails.logger`.
- **Silent failures** — Network errors and timeouts never crash your application.
- **Pause/Resume** — Globally toggle log shipping at runtime via `UpStreamer.config.enabled`.
- **Automatic fallback** — Logs and events go to stderr or `Rails.logger` when the remote is down, no config needed.

## Requirements

- **Ruby** 4.0.5+
- **PostgreSQL** 16+
- **Rails** 8.1 (server)
- **Bundler**

## Quick Start (Server)

```bash
git clone https://github.com/binilsn/up-streamer.git
cd up-streamer
bundle install
bin/rails db:create db:migrate
bin/rails server
```

The server starts on `http://localhost:3000`.

### Environment Variables

| Variable       | Default | Description                  |
| -------------- | ------- | ---------------------------- |
| `DATABASE_URL` | —       | PostgreSQL connection string |
| `PORT`         | `3000`  | Puma listen port             |

## Client Gem

The `up-streamer-client` gem sends logs from your Ruby or Rails application to the Up Streamer API.

### Install via Git

Add this to your `Gemfile`:

```ruby
gem 'up-streamer-client', github: 'binilsn/up-streamer', glob: 'up-streamer-client/*.gemspec'
```

Then run:

```bash
bundle install
```

### Configure

Create `config/initializers/up_streamer.rb`:

```ruby
UpStreamer.configure do |c|
  c.api_endpoint = 'http://127.0.0.1:3001/api/v1'
  c.access_token = 'your-service-token-here'
end

# Optional: forward all Rails.logger calls to the API
Rails.application.config.logger = UpStreamer::Logger.new
```

Or use environment variables:

```bash
UP_STREAMER_ENDPOINT=http://127.0.0.1:3001/api/v1
UP_STREAMER_ACCESS_TOKEN=your-service-token-here
```

### Pause/Resume Log Shipping

Toggle log shipping globally at runtime without restarting your application:

```ruby
# Pause — logs are redirected to the local fallback
UpStreamer.config.enabled = false

# Resume — logs ship to Up Streamer again
UpStreamer.config.enabled = true
```

### Automatic fallback

No configuration needed. Logs and events are never silently dropped:

- **`UpStreamer::Logger`** defaults to writing to stderr when the remote is down or disabled.
- **Railtie** (controller/job auto-capture) writes to `Rails.logger` as the fallback.

To redirect fallback output to a file instead of stderr:

```ruby
Rails.application.config.logger = UpStreamer::Logger.new(
  fallback_logger: Logger.new(Rails.root.join("log/#{Rails.env}.log"))
)
```

| Scenario              | Logger             | Railtie                  |
| --------------------- | ------------------ | ------------------------ |
| Enabled, API succeeds | Ships to remote    | Ships to remote          |
| Enabled, API fails    | Writes to fallback | Writes to `Rails.logger` |
| Disabled              | Writes to fallback | Writes to `Rails.logger` |

Manual `client.send_log(...)` calls also respect the `enabled` flag and return `true` silently when paused.

### What Gets Captured Automatically

| Event                                   | How                                                         |
| --------------------------------------- | ----------------------------------------------------------- |
| Every controller action                 | ✅ Built-in — method, path, status, duration, exceptions    |
| Every Active Job                        | ✅ Built-in — job class, ID, queue, arguments, duration     |
| Explicit `Rails.logger.info(...)` calls | ✅ Only if you set `config.logger = UpStreamer::Logger.new` |

### Send a Log Manually

```ruby
client = UpStreamer::Client.new
client.send_log(
  level: 'error',
  message: 'Connection timeout',
  hostname: 'prod-01',
  error_code: 'TIMEOUT_500',
  metadata: { region: 'us-east-1' }
)
```

### Log Parameters

| Param        | Required | Default  | Description                                  |
| ------------ | -------- | -------- | -------------------------------------------- |
| `message`    | yes      | —        | Log message text                             |
| `level`      | no       | `'info'` | `debug`, `info`, `warn`, `error`, `critical` |
| `hostname`   | no       | —        | Source hostname                              |
| `error_code` | no       | —        | Error code identifier                        |
| `timestamp`  | no       | now      | ISO8601 timestamp string                     |
| `metadata`   | no       | `{}`     | Arbitrary JSON object                        |

### Silent Failures

Timeouts, connection refused, and blank tokens return `false` silently. Other HTTP errors (auth, server errors) log a warning. Your application never crashes if the Up Streamer service is unreachable.

## API

| Method | Endpoint                | Description                          |
| ------ | ----------------------- | ------------------------------------ |
| `POST` | `/api/v1/logs`          | Ingest a log entry                   |
| `GET`  | `/api/v1/logs`          | List logs (paginated, filterable)    |
| `GET`  | `/api/v1/logs/:id`      | Retrieve a single log entry          |
| `POST` | `/api/v1/server_checks` | Ingest a server check result         |
| `GET`  | `/api/v1/server_checks` | List latest server check per service |

All API requests require a Bearer token:

```
Authorization: Bearer <your_access_token>
```

### Server Check API

Ingest health check results:

```bash
curl -X POST http://localhost:3000/api/v1/server_checks \
  -H "Authorization: Bearer <your_access_token>" \
  -H "Content-Type: application/json" \
  -d '{
    "status": "up",
    "response_time_ms": 142,
    "ssl_valid": true,
    "checked_at": "2026-07-29T10:00:00Z"
  }'
```

| Param              | Required | Default | Description                      |
| ------------------ | -------- | ------- | -------------------------------- |
| `status`           | no       | `"up"`  | `up`, `down`, or `degraded`      |
| `response_time_ms` | no       | —       | Response time in milliseconds    |
| `ssl_valid`        | no       | —       | Whether SSL certificate is valid |
| `ssl_expires_at`   | no       | —       | SSL certificate expiry timestamp |
| `ssl_issuer`       | no       | —       | SSL certificate issuer           |
| `checked_at`       | no       | now     | ISO8601 timestamp                |
| `metadata`         | no       | `{}`    | Arbitrary JSON object            |

## Webhook Endpoints

Server checks can also be ingested via webhooks, with pluggable adapters for different monitoring tools.

### Managing Webhook Endpoints

1. Go to **Services** in the sidebar
2. Click **Add Endpoint** next to a service
3. Select the adapter type (**UpTimer** or **Generic**)
4. Configure the secret and copy the webhook URL
5. Set up the URL in your monitoring tool

### UpTimer Adapter

Expects the native UpTimer webhook payload format with JWT-based signature verification.

- **URL:** `POST /webhooks/uptimer/:token`
- **Signature header:** `X-UpTimer-Signature` (HS256 JWT)
- **Payload:** UpTimer's native nested JSON format

### Generic Adapter

Accepts a standardized check format with HMAC-SHA256 signature verification. Use this for custom monitoring tools or scripts.

- **URL:** `POST /webhooks/generic/:token`
- **Signature header:** `X-Signature-256` (HMAC-SHA256 hex digest)
- **Payload:**

```json
{
	"status": "up",
	"response_time_ms": 142,
	"ssl_valid": true,
	"ssl_expires_at": "2026-12-31T00:00:00Z",
	"ssl_issuer": "Let's Encrypt",
	"checked_at": "2026-07-29T10:00:00Z",
	"monitor_id": "optional",
	"monitor_name": "optional"
}
```

Compute the signature:

```bash
echo -n "$REQUEST_BODY" | openssl dgst -sha256 -hmac "$YOUR_SECRET"
```

Send it as:

```
X-Signature-256: <hex_digest>
```

### Profile Integration

Your webhook endpoints are listed on the **Profile** page under **🔌 Integrations**, where you can see the provider, status, and last ping time for each endpoint.

## Builtin Health Checks

The **Builtin** adapter performs proactive health checks without any third-party tool. The system pings your service's URL directly at regular intervals.

### Setup

1. When creating or editing a **Service**, enter its health-check URL:

   ```
   Name: payment-api
   URL:  https://payment-api.example.com/health
   ```

2. Create a webhook endpoint with **"Builtin"** as the provider:

   ```
   Provider: [Builtin ▼] [Add Endpoint]
   ```

3. That's it. The system automatically pings the URL every 30 seconds and records the results.

### How It Works

```
Every 30 seconds:
  PerformBuiltinChecksJob
    └─ BuiltinCheckService (HTTP GET → service.url)
         ├─ 2xx/3xx → status: up
         ├─ 5xx     → status: degraded
         ├─ timeout → status: down
         └─ refused → status: down
              └─ ServerCheck.create!
                   └─ EvaluateServerCheckAlertJob
                        └─ Alert (if down/degraded)
```

### What Gets Measured

| Metric          | Source                         |
| --------------- | ------------------------------ |
| Response status | HTTP response code             |
| Response time   | Wall-clock milliseconds        |
| SSL validity    | Certificate check (HTTPS only) |
| SSL issuer      | Certificate issuer name        |
| SSL expiry      | Certificate expiration date    |

### Best Practices

- Use a lightweight health-check endpoint (e.g., `/health` or `/up`) rather than the main application route
- Ensure the endpoint returns `2xx` when healthy and `5xx` when degraded
- Set a reasonable timeout — the Builtin adapter uses a 10-second timeout

## Server Check Alerts

When a server check reports `down` or `degraded` status, an alert is automatically created and shown as a banner on the Dashboard. When the service returns to `up`, the alert is auto-resolved.

- Alerts appear as **red banners** (critical) or **amber banners** (high severity) at the top of the Dashboard
- Alerts are broadcast in real-time via ActionCable
- View all alerts on the **Alerts** page
- Server check alerts have `source: "server_check"` to distinguish them from log-based alerts

## Development (Client Gem)

```bash
cd up-streamer-client
bin/setup          # Install dependencies
bundle exec rspec  # Run tests
bundle exec rubocop # Lint
bin/console        # Interactive console
```

## License

MIT License — see [LICENSE](LICENSE).
