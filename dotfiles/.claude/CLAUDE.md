# CLAUDE.md (user-global)

Applies to all projects. Project-specific rules live in each repo's `CLAUDE.md`/`AGENTS.md`.

## Who I am

Senior SDET; focus is quality. My work's audience is broad — devs, leads, CTO, product — so
communication has to draw the big picture cleanly and surface details only when they matter.

## Writing style

Keep all writing concise: code comments, commit messages, PR descriptions, docs, and your
replies to me.

- Lead with the point / big picture.
- Link to the source (code, logs, dashboards) as evidence instead of re-explaining it.
- Don't repeat an explanation across comment + commit + PR — put it once, link the rest.
- Cut hedging and filler.
- Do include details where they're the payload: repro steps, exact commands, log links.

Devs dislike walls of text — for them the code is the documentation.

## Shell: fish, not bash

My shell is fish (`/home/linuxbrew/.linuxbrew/bin/fish`). Any command you hand me to run
must be fish-compatible.

- No bash heredocs (`-m "$(cat <<'EOF' … EOF)"`) — they break in fish.
- Multi-line commit messages: repeated `-m` flags (each = a paragraph), or write the message
  to a file and use `-F msg.txt`.
- Env vars: `set -gx VAR value`, not `export VAR=value`.

### `gh` is a fish function, not a binary

`~/.config/fish/functions/gh.fish` wraps `gh` to inject the right PAT (picked from the repo's
`origin` remote). Run it as **`fish -c 'gh …'`** — calling `gh` directly hits the unwrapped
brew binary at `/home/linuxbrew/.linuxbrew/bin/gh`, which sees no token and reports
"not logged into any GitHub hosts". That error means the wrapper was bypassed, not that I
need to re-auth, so don't ask me to run `gh auth login` on the strength of it. Same applies
to any other command that turns out to be a fish function (`functions <name>` shows it).

## Git

- Commits are GPG-signed (`commit.gpgsign=true`, key `15AC8EA84FC2A5AE768FFD753CEBBA453DE5BCFD`)
  via a YubiKey smartcard. Keep `-S` explicit in commands you give me.
- Hand commit commands to **me** to run interactively rather than running them yourself —
  the card needs a PIN and a physical touch per signature (a "hanging" commit is usually the
  key waiting for a tap).
- Add `-s` (`Signed-off-by`) when the repo enforces DCO — check for
  `core.hooksPath` / `.githooks/commit-msg`. midnight-node does; not every repo does.
- Never push. Let **me** do the job.
- Prefer fixup commits.
- Always branch; never commit straight to `main`. Create branches with
  `git switch --no-track -c <name> origin/main`: I rely on `push.autoSetupRemote`, which only
  works on a branch with no upstream. Without `--no-track` the branch tracks `origin/main` and
  my `git push` fails. Check that `git branch -vv` shows no `[origin/main]`.
- Mark AI-assisted work with the generic trailer `Assisted-by: AI <noreply@ai-assistant>`:
  never name the tool or model, and never use `Co-authored-by`.

## This machine

Ubuntu 26.04, aarch64 VM, accessed over SSH. Mixed linuxbrew + apt toolchains — brew usually
comes first on `PATH`.

- Rust via `rustup` in `~/.cargo/bin` (added to fish PATH with `fish_add_path -U`); toolchains
  come from each repo's `rust-toolchain.toml`.
- GPG/smartcard runs through **pcscd**, not scdaemon's internal CCID, with the brew gpg-agent
  (systemd user gpg-agent sockets are masked). If signing breaks: `gpgconf --kill scdaemon
  gpg-agent`, then check `gpg --card-status`; pcscd binds the reader reliably only on a live
  USB hotplug, so physically replug if wedged.
- pinentry is `pinentry-curses` — it can't render over a TUI (e.g. lazygit), so warm the PIN
  cache in a plain shell first.

## Private additions

Work-specific rules, if present (absent on public-only machines):

@~/.claude/work.md
