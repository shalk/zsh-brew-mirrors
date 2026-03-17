# zsh-brew-mirrors

A zsh plugin that manages multiple Homebrew mirror sources (TUNA, USTC, Aliyun) with intelligent switching, persistent config, and tab completion.

## Features

- Switch between TUNA, USTC, and Aliyun mirrors with a single command
- Persist your mirror choice across shell sessions
- Probe latency of all mirrors and auto-select the fastest
- Tab completion for all subcommands and mirror names
- Compatible with oh-my-zsh, zinit, zplug, and manual sourcing

## Installation

### oh-my-zsh

```zsh
git clone https://github.com/shalk/zsh-brew-mirrors \
  ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-brew-mirrors
```

Then add `zsh-brew-mirrors` to the `plugins` array in your `.zshrc`:

```zsh
plugins=(... zsh-brew-mirrors)
```

### zinit

```zsh
zinit light shalk/zsh-brew-mirrors
```

### zplug

```zsh
zplug "shalk/zsh-brew-mirrors"
```

### Manual

```zsh
source /path/to/zsh-brew-mirrors/zsh-brew-mirrors.plugin.zsh
```

## Usage

```
brew-mirror <subcommand> [args]

Subcommands:
  use <tuna|ustc|aliyun>  Switch to a specific mirror and persist the choice
  reset                   Restore official Homebrew sources
  current                 Show current mirror and active env vars
  check                   Probe and display latency for all mirrors
  auto                    Probe mirrors and switch to the fastest one
  help                    Show this help message
```

### Examples

```zsh
# Switch to TUNA mirror
brew-mirror use tuna

# Check latency for all mirrors
brew-mirror check
# Mirror     Latency (s)
# ------     -----------
# tuna       0.045266
# ustc       0.062134
# aliyun     0.089421

# Auto-select the fastest mirror
brew-mirror auto

# Show current active mirror and env vars
brew-mirror current

# Reset to official Homebrew sources
brew-mirror reset
```

## Configuration

### Persistence

The active mirror is saved to `~/.config/zsh-brew-mirrors/mirror` (respects `$XDG_CONFIG_HOME`). On each new shell session the plugin reads this file and exports the appropriate `HOMEBREW_*` environment variables automatically.

### Startup Auto-Switch (oh-my-zsh)

To automatically probe and switch to the fastest mirror on every shell startup, add this to your `.zshrc` **before** loading plugins:

```zsh
zstyle ':omz:plugins:zsh-brew-mirrors' auto-on-startup yes
```

> Note: this runs a network probe on every shell startup which adds ~5 seconds of latency. It is disabled by default.

## Environment Variables Set

| Variable | Description |
|---|---|
| `HOMEBREW_BREW_GIT_REMOTE` | Git remote for the main Homebrew repo |
| `HOMEBREW_CORE_GIT_REMOTE` | Git remote for homebrew-core formulae |
| `HOMEBREW_BOTTLE_DOMAIN` | Download domain for pre-built bottles |
| `HOMEBREW_API_DOMAIN` | API domain for formula metadata |

## Mirror URLs

| Mirror | Brew Git | Core Git | Bottles / API |
|--------|----------|----------|---------------|
| tuna   | mirrors.tuna.tsinghua.edu.cn | mirrors.tuna.tsinghua.edu.cn | mirrors.tuna.tsinghua.edu.cn |
| ustc   | mirrors.ustc.edu.cn | mirrors.ustc.edu.cn | mirrors.ustc.edu.cn |
| aliyun | mirrors.aliyun.com | mirrors.aliyun.com | mirrors.aliyun.com |

## License

MIT
