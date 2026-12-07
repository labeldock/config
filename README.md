# config

A personal collection of git, tmux, shell, terminal, and CLI-tool configs.

This repo is dual-mode: you can either clone it and run `onboard`, or open any template file on GitHub and copy it by hand into your home directory — both paths land on the same baseline.

# install

You must have git installed. Then:

```bash
cd ~ && git clone https://github.com/labeldock/config.git
~/config/onboard
```

`onboard` opens an arrow-key / Space / Enter / Esc menu. Picking `install → Recommend` installs brew + mise + a global CLI toolset in one go; the `config` and `ai-config` submenus apply dotfile / XDG templates with a status badge and a diff-prompt flow so existing settings aren't silently overwritten.

`doctor` scans `~/.bashrc`, `~/.zshrc`, `~/.bash_profile`, `~/.zprofile` and `~/.profile` for broken settings and fixes the ones you pick: hardcoded `mise` paths that no longer exist, duplicate onboard lines, `#~/config:<tag>:source` lines pointing at a moved repo, `eval "$(<path> ...)"` / `source <path>` lines whose target is gone, a second `mise activate`, and a missing `brew shellenv` on macOS. The original file is backed up as `<rc>.onboard-backup-<timestamp>`, and broken lines are commented out rather than deleted. It also runs without the menu:

```bash
~/config/onboard doctor           # pick what to fix
~/config/onboard doctor --yes     # fix everything found
~/config/onboard doctor --check   # report only; exit 1 if anything is wrong
```

# What we prefer here

This is a personal taste. If any of it looks useful, feel free to borrow.

## Tools we like (install submenu)

We reach for [Homebrew](https://brew.sh) as the system package manager and [mise](https://mise.jdx.dev) for runtime versions. On top of that, these are the CLI tools we keep globally installed via mise:

| Category | Tools |
| --- | --- |
| Text processing | `jq`, `yq` |
| File / search | `fd`, `ripgrep` |
| Git workflow | `lazygit`, `delta` |
| File browsing | `yazi` |
| Shell productivity | `fzf`, `zoxide` |
| Terminal multiplexer | `herdr` |

`Recommend` installs the lot in one go. Anything already on `$PATH` is shown as `(installed)` and skipped.

## Configs we use

Templates live in two directories, each mapping to a destination:

| Source directory | Destination | Examples |
| --- | --- | --- |
| [`dotfiles.templates/`](./dotfiles.templates) | `$HOME/...` | `.gitconfig`, `.tmux.conf`, `.nanorc`, `.tm_properties`, `tmux.bashrc.template`, `herdr.bashrc.template` |
| [`xdg_config.templates/`](./xdg_config.templates) | `$HOME/.config/...` | `ghostty/config`, `opencode/*.json`, `yazi/keymap.toml` |

When you pick a menu item, one of these strategies applies:

| Strategy | When used | Behaviour |
| --- | --- | --- |
| **copy** | plain config files (nanorc, tmux.conf, ghostty/config, tm_properties, opencode JSON) | missing → copy; differs → show unified diff and ask before overwriting; identical → no-op |
| **source** | shell rc snippets (`completion.bashrc.template`, `tmux.bashrc.template`, `herdr.bashrc.template`, `claude/.bashrc.template`, `opencode/.bashrc.template`) | appends a single `[ -f <template> ] && . <template>` line to `~/.bashrc` / `~/.zshrc`, tagged with a marker comment so it runs exactly once |
| **gitconfig-merge** | `.gitconfig` | per-key upsert: template keys overwrite matching keys in the target, keys that exist only in the target are preserved, and sections that exist only in the target (e.g. `[user]`, `[credential "..."]`, `[core]`, `[delta]`) are left untouched |
| **toml-merge** | `yazi/keymap.toml` | parses `[[mgr.prepend_keymap]]` blocks, replaces matching blocks by their `on =` key, appends new ones; user-added keys and non-block comments are preserved |

The merge logic lives in [`lib/gitconfig_merge.py`](./lib/gitconfig_merge.py) and [`lib/toml_merge.py`](./lib/toml_merge.py); `onboard` calls them via `python3`.

## Menu items at a glance

| Submenu | Items |
| --- | --- |
| `install` | `Recommend`, `Brew`, `Mise` |
| `config` | `gitconfig`, `nanorc`, `tmux`, `herdr`, `ghostty`, `tm_properties`, `yazi`, `completion` |
| `ai-config` | `opencode`, `claude` |

Each item shows a status badge so you can see where you stand before touching anything: `+ missing`, `= in sync`, `~ diff`, `~ partial`, `= sourced`, `+ not sourced`.

# TMUX helpers

Helpers are defined in [`dotfiles.templates/tmux.bashrc.template`](./dotfiles.templates/tmux.bashrc.template). Run `onboard` and pick `tmux` to apply — that copies `.tmux.conf` and sources the helpers into `~/.bashrc` / `~/.zshrc`.

* `tzn` : create or attach a session named `parent-current` dir
* `tza` : attach and pick from the full session/window tree
* `tzt [session]` : attach and pick a window within one session (defaults to current)
* `tzl` : list sessions

`tzn` / `tza` / `tzt` refuse to start tmux inside herdr (`HERDR_ENV=1`) to avoid nesting; add `--force` (e.g. `tzn --force`) to start it anyway. `tzl` only lists sessions, so it runs anywhere without a warning; running `tmux` directly is not affected either.

# HERDR helpers

Helpers for [herdr](https://herdr.dev) are defined in [`dotfiles.templates/herdr.bashrc.template`](./dotfiles.templates/herdr.bashrc.template). Install herdr from `onboard` → `install` → `Recommend` (or `mise use -g herdr`), then pick `config` → `herdr` to source the helpers into `~/.bashrc` / `~/.zshrc`.

* `hzn` : create or attach a session named `parent-current` dir (same naming as `tzn`)
* `hzt` : launch or attach the default session
* `hza` : pick a session from the list and attach — arrow keys when `fzf` is installed, otherwise type its number
* `hzl` : list sessions (`herdr session list`; extra args such as `--json` pass through)

`hzn` / `hzt` / `hza` refuse to start herdr inside tmux (`$TMUX`) to avoid nesting; add `--force` (e.g. `hzn --force`) to start it anyway. `hzl` only lists sessions, so it runs anywhere without a warning; running `herdr` directly is not affected either.

# CLAUDE alias

Aliases are defined in [`dotfiles.templates/.claude/.bashrc.template`](./dotfiles.templates/.claude/.bashrc.template). Run `onboard` and pick `ai-config` → `claude` to source them into `~/.bashrc` / `~/.zshrc`.

Names are built from three parts — `c<tier><permission>`:

| Part | Value | Meaning |
| --- | --- | --- |
| prefix | `c` | claude |
| tier | `p` / `o` / `f` / `s` / `h` | `opusplan` / opus / fable / sonnet / haiku |
| permission | `asp` / `dsp` | `--permission-mode auto` / `--dangerously-skip-permissions` |

So `csasp` is a sonnet session with auto permissions, and `cfdsp` is a fable session that skips permission prompts. Every alias sets `CLAUDE_CODE_NO_FLICKER=1`.

| | `asp` (auto) | `dsp` (skip) |
| --- | --- | --- |
| plan — opusplan | `cpasp` | `cpdsp` |
| opus | `coasp` | `codsp` |
| fable | `cfasp` | `cfdsp` |
| sonnet | `csasp` | `csdsp` |
| haiku | `chasp` | — (haiku does not support `--dangerously-skip-permissions`) |

**Windows PowerShell** — the same aliases, plus `pswin` / `pstab` (open a new pwsh window / Windows Terminal tab at the current or given directory), live in [`windows/code-alias.ps1`](./windows/code-alias.ps1). Run `windows/code-alias-setup.cmd` to see what is linked, what changed and what is left over in your profiles, then link the file into the PowerShell 7 and Windows PowerShell 5.1 profiles and clean up old definitions (backups are kept). The profiles point at the repo file, so `git pull` updates the aliases.

## 1M context

The opusplan / opus / fable / sonnet aliases pass a plain model name, with no `[1m]` suffix, because all four already resolve to a 1M context window — measured, not assumed:

| `--model` | resolves to | context window |
| --- | --- | --- |
| `sonnet` | `claude-sonnet-5` | 1,000,000 |
| `opus` | `claude-opus-5` | 1,000,000 |
| `fable` | `claude-fable-5-1` | 1,000,000 |
| `opusplan` | `claude-sonnet-5` (execute) | 1,000,000 |

`[1m]` earns its place when you pin a **version** instead of an alias — there the default is the small window: `claude-opus-4-6` gets 200K, `claude-opus-4-6[1m]` gets 1M. A version pin is the usual reason a session feels unexpectedly short. It composes with `ANTHROPIC_DEFAULT_OPUS_MODEL`, so `ANTHROPIC_DEFAULT_OPUS_MODEL=claude-opus-4-6` plus `--model "opus[1m]"` resolves to `claude-opus-4-6[1m]` at 1M.

Two traps if you do write it: `[1m]` is a glob pattern in zsh, so the model argument must be quoted or the command dies with `no matches found`; and 1M is account-gated, so where it isn't granted `[1m]` fails with "not available for your account" while the bare alias would have run. `CLAUDE_CODE_DISABLE_1M_CONTEXT` also turns the suffix off. See [model-config#extended-context-with-1m](https://code.claude.com/docs/en/model-config#extended-context-with-1m).

# GIT alias

Aliases are defined in [`dotfiles.templates/.gitconfig`](./dotfiles.templates/.gitconfig). Run `onboard` and pick `gitconfig` to apply. Click a section to expand.

<details>
<summary><strong>status / diff</strong></summary>

* `s` : branch list + status
* `ss` : short status (`status -sb`)
* `dun` : unstaged diff (`diff`)
* `din` : indexed diff (`diff --cached`)
* `d-1` : diff HEAD^..HEAD
* `c <pattern>` : grep git config

</details>

<details>
<summary><strong>checkout / branch</strong></summary>

* `ch` : checkout
* `fs <name>` : feature start — `checkout -b`
* `fd` : feature delete — delete current branch (master protected)

</details>

<details>
<summary><strong>add</strong></summary>

* `aa` : add --all
* `ai` : add --interactive
* `ap` : add --patch

</details>

<details>
<summary><strong>commit</strong></summary>

* `cm <msg>` : commit -m
* `cma` : commit --amend
* `cmau` : commit --amend --reset-author
* `undo` : reset HEAD^
* `pick` : cherry-pick

</details>

<details>
<summary><strong>push / pull</strong></summary>

* `pushf` : push -f
* `pullf` : fetch tags + hard reset to origin

</details>

<details>
<summary><strong>remote branch</strong></summary>

* `rch <branch>` : checkout remote branch as local
* `rp` : push current branch to origin
* `rpp` : push with --set-upstream
* `rd` : delete remote branch matching current + unset upstream

</details>

<details>
<summary><strong>git lfs</strong></summary>

* `lfss` : lfs status
* `lfsls` : lfs ls-files
* `lfa <pattern>` : lfs track
* `lfla` : lfs track --all
* `lfd <pattern>` : lfs untrack

</details>

<details>
<summary><strong>tag</strong></summary>

* `tt` : list tags
* `ttl` : describe latest tag
* `tts <tag>` : annotated tag
* `tss <tag>` : annotated tag + push
* `tdd <tag>` : delete local + remote tag
* `tpp` : push --tags

</details>

<details>
<summary><strong>user config</strong></summary>

* `gun` : config user.name
* `gue` : config user.email
* `gut` : list current user.* config

</details>

<details>
<summary><strong>credential helper</strong></summary>

* `gcn` : cache credentials (no timeout)
* `gcc` : cache credentials (default timeout)
* `gcd` : unset credential helper

</details>

<details>
<summary><strong>rebase</strong></summary>

* `squash <n>` : rebase -i HEAD~n

</details>

<details>
<summary><strong>graph / log</strong></summary>

* `gg` : current branch graph
* `gga` : all branch graph
* `ggr` : remote graph
* `ggra <author>` : remote graph by author

</details>

# Thanks

[A reference code](https://github.com/dsdstudio/dotfiles)

See [PRINCIPLES.md](./PRINCIPLES.md) for the intent and direction of this repo.

---

# Agent mode

**If you are an AI agent reading this repo on a user's behalf, treat this section as your operating contract.**

Your job is to perform the same work `onboard` would, without requiring the user to launch the CLI. Workflow:

1. **Listen.** Ask the user which install items (from the `install` submenu) or configs (from `config` / `ai-config`) they want. If the request is vague — "set this machine up" — default to the `Recommend` baseline plus every `config` item that is currently `missing`.

2. **Preview.** Before touching the filesystem, state briefly what will change: which destination paths, which strategy (`copy` / `source` / `toml-merge`), and whether the target is currently `missing`, `in sync`, or `diff` / `partial`. For `diff` / `partial` targets, show the unified diff and ask the user to approve the overwrite or merge. Never silently clobber an existing file.

3. **Apply.** Perform the action directly — you do not need to invoke `~/config/onboard`. Use the strategy tables above as your spec:
   - `copy`: create the destination directory if needed, then write the template content. If the destination exists and differs, only overwrite after the user approves the diff.
   - `source`: append `[ -f "<template-path>" ] && . "<template-path>" #~/config:<tag>:source` to both `~/.bashrc` and `~/.zshrc`. The trailing `#~/config:<tag>:source` marker makes this idempotent — skip files that already contain the marker.
   - Combined items: `tmux` is copy (`.tmux.conf`) plus source (`tmux.bashrc.template`, tag `tmux`). `herdr` is source only (`herdr.bashrc.template`, tag `herdr`). `opencode` is copy (`opencode-*.json`) plus source (`.bashrc.template`, tag `opencode`).
   - `gitconfig-merge`: for `.gitconfig`, shell out to `python3 lib/gitconfig_merge.py merge <template> <target>`. Template keys upsert into the target at key granularity; target-only keys and target-only sections (including `[user]`, `[credential "..."]`, `[core]`, `[delta]`, `[merge]`) are preserved verbatim. There is no per-key diff prompt — a single unified diff is shown over the whole file and the user confirms once.
   - `toml-merge`: for `yazi/keymap.toml`, either shell out to `python3 lib/toml_merge.py merge <template> <target>` or reproduce its logic (match `[[mgr.prepend_keymap]]` blocks by their `on =` line, replace matches, append the rest, leave everything else untouched).

4. **Install items** (`Recommend` / `Brew` / `Mise`) still require running the respective installers — drive them from the shell as the scripts in [`lib/onboard.sh`](./lib/onboard.sh) do. You may reuse that file directly.

5. **Be conservative.** Templates in this repo are the single source of truth, but the *user's* customizations take precedence when they conflict. Favour merge over overwrite when both sides are meaningful (the yazi case), and always ask before replacing a `diff` target.

6. **Summarize.** At the end, report what you changed, per file, using the same status vocabulary (`missing → copied`, `diff → overwritten`, `partial → merged`, `not sourced → sourced`, etc.).
