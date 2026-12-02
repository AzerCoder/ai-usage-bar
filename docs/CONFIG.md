# Configuration and details

Everything the [README](../README.md) leaves out.

## Config file

`~/.config/usage-bar/config.json`, written on first run with the accounts the app finds. Open it with **… → Open config…** and use **… → Reload config** after editing. Example: [`config.example.json`](../config.example.json).

```json
{
  "refreshMinutes": 5,
  "menuBarAccount": "work",
  "claude": [
    { "name": "work", "configDir": "~/.claude" },
    { "name": "personal", "label": "reserve", "configDir": "~/.claude-personal" }
  ],
  "agy": [
    { "name": "agy", "enabled": true },
    { "name": "agy2", "home": "~/.agy-accounts/agy2", "enabled": true }
  ],
  "quotaFile": null
}
```

| Key | Meaning |
|---|---|
| `refreshMinutes` | How often to refresh (default 5). Claude is never polled more often than every 5 minutes. |
| `menuBarAccount` | `name` of the Claude account shown in the menu bar (default: the first one). |
| `claude[].name` | Display name (shown upper-case). |
| `claude[].label` | Optional text next to the name. The label `reserve` also draws that card quieter. |
| `claude[].configDir` | The account's Claude Code config dir (what you'd put in `CLAUDE_CONFIG_DIR`). |
| `claude[].keychainService` | Optional. Override the keychain item name (normally derived from `configDir`, see below). |
| `claude[].home` | Optional. A profile `HOME` with its own `Library/Keychains/login.keychain-db`. Omit for your normal account. |
| `claude[].bin` | Optional. Launcher to run instead of `claude` from **… → Claude accounts**. |
| `agy[].name` | Display name. |
| `agy[].home` | Optional. The `HOME` to run `agy` with (see below). Omit for your normal account. |
| `agy[].bin` | Optional. Your own launcher to run instead of `agy` (e.g. a wrapper script per account). Used for fetching and for **Sign in**. |
| `agy[].enabled` | Toggle in **… → Agy accounts** or here. Disabled accounts are not queried. |
| `quotaFile` | Optional path to a JSON file to read **instead of** fetching anything (see below). `null` = fetch natively. |

## Several Claude accounts

Claude Code keeps one config dir per account: `CLAUDE_CONFIG_DIR=~/.claude-work claude`. Add each dir to `claude` (folders named `~/.claude-*` are found on first run).

Keychain item names follow Claude Code's rule: `Claude Code-credentials` for `~/.claude`, and `Claude Code-credentials-<first 8 hex of sha256(absolute dir path)>` for any other dir. If the token is not in the keychain, the app falls back to `<configDir>/.credentials.json`.

**… → Claude accounts** opens Terminal with `claude` for that account, to sign in or start a session.

## Several agy accounts

`agy` keeps its login in the keychain of `$HOME`, so a second account is a second home folder, e.g. `~/.agy-accounts/agy2`
(every folder there is added on first run; otherwise add `{ "name": "agy2", "home": "~/.agy-accounts/agy2" }`).
Click **Sign in** on its row, log in with the other Google account in Terminal, type `/quit`, then click refresh.

A bare folder has no keychain, and macOS would answer agy with *"Keychain Not Found"*. So before it runs agy there, the app gives the
folder its own password-less keychain (`Library/Keychains/login.keychain-db` inside it). Your own keychain is never touched.
Sign in through the app the first time rather than running `HOME=… agy` yourself, so that keychain exists.

## `quotaFile` (for scripts)

If you already have a script that collects limits, point `quotaFile` at its JSON output and the app only reads it (no network, no `agy` calls). Re-read every 10 s.

```json
{
  "ts": 1792496000,
  "claude": { "work": { "five_hour": {"pct": 59, "resets": 1792510000}, "seven_day": {"pct": 27, "resets": 1792922400} } },
  "agy":    { "agy":  { "gemini": { "week": {"remaining": 96, "resets": 1792800000}, "five": {"remaining": 100, "resets": 1792510000} },
                        "claude": { "week": {"remaining": 98, "resets": 1793000000}, "five": {"remaining": 100, "resets": 1792510000} },
                        "needs_login": false } }
}
```

`ts` / `resets` are Unix seconds. Claude windows are `pct` = % **used**; agy windows are `remaining` = % **left** (the app shows used).
Keys match `name` in the config, case-insensitively. Windows whose `resets` time has passed are shown as 0%.

## How it works

| What | How |
|---|---|
| Claude limits | `GET https://api.anthropic.com/api/oauth/usage` with your own OAuth token (`Authorization: Bearer …`, `anthropic-beta: oauth-2025-04-20`). The response has `five_hour` / `seven_day` utilisation and reset times. |
| agy limits | Runs `agy -p /usage --output-format json` (with `HOME` set for extra accounts) and reads the quota groups agy reports: Gemini, and Claude & GPT when your plan has them. agy talks to Google itself; the app doesn't. |
| Signed-out agy | Only re-checked when you refresh by hand, because agy then starts its browser sign-in. An account that worked before is retried once before it shows *Needs login*, so a network hiccup doesn't log it out. |
| Rate limits | Each Claude account is called at most once per 5 minutes. On HTTP 429 the app honours `Retry-After` (otherwise backs off 15 min, doubling, max 1 h), keeps the last good numbers and marks the data stale (orange dot). |
| Cache | `~/Library/Caches/dev.thexayotbe.usage/cache.json`: last numbers and back-off timers, so relaunching doesn't re-poll. **No tokens are ever written to disk or logs.** |

The app talks to **`api.anthropic.com` only**, with your own token: no telemetry, no analytics, no third-party servers.

## Develop

```bash
cd app && swift build
.build/debug/Usage --check                 # fetch and print every account, then quit
.build/debug/Usage --show [--details]      # open the popover (and the details window) at launch
.build/debug/Usage --snapshot /tmp/usage   # render the UI to PNG files, then quit
../design/screenshots.sh                   # re-render the screenshots in design/ with sample numbers
```

`USAGE_BAR_CONFIG=/path/config.json` and `USAGE_BAR_CACHE=/path/dir` point the app at a scratch config and cache. See [CONTRIBUTING.md](../CONTRIBUTING.md).
