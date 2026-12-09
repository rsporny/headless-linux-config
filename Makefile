# Variables
SHELL_FILE := /etc/shells

# List of dotfiles to backup/restore
DOTFILES = \
    .config/git/config \
    .config/fish/config.fish \
    .config/fish/functions \
    .config/fish/completions \
    .config/lazygit/config.yml \
    .gnupg/gpg-agent.conf \
    .gnupg/scdaemon.conf \
    .config/direnv/direnv.toml \
    .config/nvim \
    .local/bin/osc52-copy \
    .local/bin/git-credential-org \
    .config/git/hooks \
    .claude/CLAUDE.md

BACKUP_DIR = dotfiles

# Optional private overlay: a sibling repo with the same dotfiles/ layout and an
# overlay.mk that sets PRIVATE_DOTFILES (and any extra targets). Absent → no-op.
PRIVATE_DIR ?= $(HOME)/repos/headless-linux-config-private
PRIVATE_DOTFILES =
-include $(PRIVATE_DIR)/overlay.mk


# Print section header
define print_header
	@echo ""
	@echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
	@echo "$(1)"
	@echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
endef

# Copy a list of $HOME-relative paths between two roots: $(1)=list $(2)=src $(3)=dst
define copy_list
	@for file in $(1); do \
		src="$(2)/$$file"; \
		dest="$(3)/$$file"; \
		if [ -e "$$src" ]; then \
			mkdir -p "$$(dirname $$dest)"; \
			if [ -d "$$src" ]; then \
				cp -av "$$src" "$$(dirname $$dest)"; \
			else \
				cp -v "$$src" "$$dest"; \
			fi \
		else \
			echo "⚠️  Warning: $$src not found. Skipping."; \
		fi \
	done
endef


# Targets
all: restore install settings gpg

backup:
	$(call print_header,💾 Backing up dotfiles to '$(BACKUP_DIR)'...)
	$(call copy_list,$(DOTFILES),$(HOME),$(BACKUP_DIR))
ifneq ($(strip $(PRIVATE_DOTFILES)),)
	$(call print_header,🔒 Backing up private overlay to '$(PRIVATE_DIR)/dotfiles'...)
	$(call copy_list,$(PRIVATE_DOTFILES),$(HOME),$(PRIVATE_DIR)/dotfiles)
endif
	@echo "✅ Backup finished."

restore:
	$(call print_header,🚚 Restoring dotfiles to $(HOME)...)
	$(call copy_list,$(DOTFILES),$(BACKUP_DIR),$(HOME))
ifneq ($(strip $(PRIVATE_DOTFILES)),)
	$(call print_header,🔒 Restoring private overlay from '$(PRIVATE_DIR)/dotfiles'...)
	$(call copy_list,$(PRIVATE_DOTFILES),$(PRIVATE_DIR)/dotfiles,$(HOME))
endif
	@chmod +x "$(HOME)/.local/bin/osc52-copy" 2>/dev/null || true
	@echo "✅ Dotfiles restored successfully."

install:
	$(call print_header,✨ Installing tools via Homebrew...)
	brew install fish git gnupg pinentry  # essentials (pinentry ships pinentry-curses)
	brew install neovim luarocks  # editor
	brew install lazygit lazydocker direnv ripgrep fd fzf wget  # tools
	brew install --cask claude-code
	@echo "✅ Tools installed successfully."

settings:
	$(call print_header,🚓 Setting up shell...)
	@echo "🐟 Ensuring Fish is in /etc/shells..."
	if ! grep -q "$(shell which fish)" $(SHELL_FILE); then \
		echo "$(shell which fish)" | sudo tee -a $(SHELL_FILE); \
	fi
	@echo "⚙️ Setting Fish as default shell..."
	chsh -s "$(shell which fish)"
	@echo "✅ System settings applied."

# YubiKey GPG smartcard on a headless VM. Run after `restore` (needs the
# gpg-agent.conf / scdaemon.conf dotfiles in place). Uses $(USER)/$(HOME);
# assumes a 'plugdev' group and a YubiKey (USB vendor 1050, set in the udev
# rule under system/udev/).
gpg:
	$(call print_header,🔑 Setting up YubiKey GPG smartcard...)
	@echo "📦 Installing smartcard stack..."
	sudo apt update && sudo apt install -y pcscd libccid yubikey-manager
	@echo "🔒 Fixing ~/.gnupg permissions..."
	chmod 700 $(HOME)/.gnupg
	@echo "💳 Installing udev + polkit rules..."
	sudo cp system/udev/70-yubikey-ccid.rules /etc/udev/rules.d/70-yubikey-ccid.rules
	sudo cp system/polkit/49-pcscd.rules /etc/polkit-1/rules.d/49-pcscd.rules
	sudo udevadm control --reload-rules && sudo udevadm trigger
	@echo "👥 Ensuring $(USER) is in the 'plugdev' group..."
	sudo usermod -aG plugdev $(USER)
	@echo "🧦 Masking systemd user gpg-agent units (so brew's agent runs)..."
	systemctl --user mask gpg-agent.socket gpg-agent-ssh.socket \
		gpg-agent-extra.socket gpg-agent-browser.socket gpg-agent.service
	@echo "▶️  Enabling pcscd..."
	sudo systemctl enable --now pcscd
	@echo "♻️  Reloading gpg daemons..."
	gpgconf --kill scdaemon gpg-agent || true
	@echo "✅ YubiKey GPG setup applied. Test: gpg --card-status"
	@echo "   (If the reader is wedged, physically unplug/replug the YubiKey.)"

# Rust build environment for the midnight-node project. NOT part of `all` —
# run explicitly (`make rust`) when prepping a VM to build midnight-node.
rust:
	$(call print_header,🦀 Setting up Rust build environment...)
	@echo "📦 Installing system build deps..."
	sudo apt update && sudo apt install -y clang libclang-dev protobuf-compiler pkg-config libssl-dev
	@echo "⚙️  Installing rustup (no toolchain; rust-toolchain.toml picks it)..."
	@if command -v rustup >/dev/null 2>&1; then \
		echo "rustup already installed, skipping."; \
	else \
		curl https://sh.rustup.rs -sSf | sh -s -- -y --default-toolchain none --profile default --no-modify-path; \
	fi
	@echo "🐟 Adding ~/.cargo/bin to fish PATH (universal)..."
	fish -c 'fish_add_path -U $$HOME/.cargo/bin'
	@echo "✅ Rust ready. In the midnight-node repo, run 'rustup show' to install"
	@echo "   the pinned toolchain/targets from rust-toolchain.toml, then 'cargo build --release'."
	@echo "   (If secp256k1-sys hits a wasm32 memmove error, add the CFLAGS_wasm32"
	@echo "   '-Wno-error=implicit-function-declaration' block to ~/.cargo/config.toml.)"

clean: backup
	$(call print_header,🧹 Removing configuration files...)
	@for file in $(DOTFILES) $(PRIVATE_DOTFILES); do \
		target="$(HOME)/$$file"; \
		if [ -e "$$target" ]; then \
			if [ -d "$$target" ]; then \
				rm -rv "$$target"; \
			else \
				rm -v "$$target"; \
			fi \
		fi \
	done
	@echo "✅ All configuration files removed."

.PHONY: all backup restore install settings gpg rust clean
