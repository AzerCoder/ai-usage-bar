# AI Usage Bar

A small macOS menu bar app that shows how much of your **Claude Code** and **Antigravity (agy)** limits you have used: the 5-hour and weekly limit of every account, in one place.

![AI Usage Bar](design/hero.png)

## Features

- **Menu bar ring:** outer ring = 5-hour limit, inner ring = weekly limit, number = 5-hour %. It turns amber, orange and red as you get close to a limit.
- **Popover:** every Claude and agy account with its limits and reset times. Click **Details** for the full breakdown.
- **Any number of accounts** for both Claude Code and agy.
- **Private:** talks only to `api.anthropic.com`, with your own login. No telemetry.

## Install

You need macOS 14 or newer and the Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/AzerCoder/ai-usage-bar.git
cd ai-usage-bar
./install.sh
```

The app is copied to `~/Applications/Usage.app` and starts right away. Look for the ring in the menu bar.
To start it with your Mac, click **… → Launch at login**.

## First run

1. The app finds your accounts by itself (`~/.claude`, `~/.claude-*`, `agy`, `~/.agy-accounts/*`).
2. macOS asks whether `security` may use **Claude Code-credentials** from your keychain. Enter your password and click **Always Allow**. This is how the app reads your Claude login.
3. If an agy account shows **Needs login**, click **Sign in**, log in in Terminal, type `/quit`, then click ↻.

## More accounts

- **Claude Code:** one config folder per account, e.g. `CLAUDE_CONFIG_DIR=~/.claude-work claude`.
- **agy:** one folder per account, e.g. `mkdir -p ~/.agy-accounts/agy2`, then click **Sign in** on its row.

Accounts you add later go in the config file: **… → Open config…**, then **… → Reload config**.
All settings are explained in [docs/CONFIG.md](docs/CONFIG.md).

## Troubleshooting

| Problem | Fix |
|---|---|
| The ring shows `–` | Run `~/Applications/Usage.app/Contents/MacOS/Usage --check` in Terminal. It prints each account's result or error. |
| "No Claude login found" | Sign in to Claude Code once, then allow the keychain prompt. |
| agy says *Needs login* | Click **Sign in**, log in, then click ↻. |
| "agy not found" | Install agy so that it is in `~/.local/bin`, `/usr/local/bin`, `/opt/homebrew/bin` or your `PATH`. |
| macOS won't open the app | `xattr -dr com.apple.quarantine ~/Applications/Usage.app` |

## Uninstall

```bash
./uninstall.sh          # remove the app
./uninstall.sh --purge  # also remove the config and cache
```

MIT licensed, see [LICENSE](LICENSE). Contributions welcome, see [CONTRIBUTING.md](CONTRIBUTING.md).
