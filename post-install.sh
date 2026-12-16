#!/bin/zsh

# This script uses zsh syntax and sources ~/.zshrc; re-run under zsh if started from bash/sh
if [ -z "$ZSH_VERSION" ]; then
  exec zsh "$0" "$@"
fi

command_exists () {
  type "$1" &> /dev/null ;
}

# Homebrew goes first on macOS: later steps need tools from the Brewfile (tmux, starship, gh)
if [[ "$(uname)" == "Darwin" ]]; then
  if ! command_exists brew && [ ! -x /opt/homebrew/bin/brew ]; then
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  fi
  # a fresh install is not on PATH yet
  for brew_bin in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    [ -x "$brew_bin" ] && eval "$("$brew_bin" shellenv)" && break
  done
  brew bundle install || echo "WARNING: brew bundle failed; fix the errors above and run: brew bundle install" >&2
fi

# Later steps (starship, rustup, zoxide, nvim, vim-plug) download with curl
if [[ "$(uname)" == "Linux" ]] && ! command_exists curl; then
  sudo apt-get update --yes
  sudo apt-get install -y curl
fi

fzf/install --all --no-update-rc
export NVM_DIR="$HOME/.nvm"
. "$NVM_DIR/nvm.sh"
echo "Install node and source nvm"
source ~/.zshrc
NVM_DEFAULT_VERSION=25.9.0

nvm install $NVM_DEFAULT_VERSION
nvm alias default $NVM_DEFAULT_VERSION
# enableCorepackPnpm # from zsh_functions, setup corepack install of pnpm

TPM_FOLDER=~/.tmux/plugins/tpm
CURR=$PWD
if [ ! -d $TPM_FOLDER ]; then
	git clone https://github.com/tmux-plugins/tpm $TPM_FOLDER
else
	echo "Already exists"
fi
$TPM_FOLDER/bin/install_plugins
if command_exists starship ; then
  echo "starship already installed"
elif [[ "$(uname)" == "Darwin" ]]; then
  echo "WARNING: starship missing; run: brew install starship" >&2
else
  chmod +x starship/starship-install.sh
  sh starship/starship-install.sh --yes
fi

if command_exists rustup ; then
  echo "rustup already installed"
else
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain stable --profile default
  source "$HOME/.cargo/env"
fi

OS="$(uname)"
echo "$OS detected"
case $OS in
'Linux')
  echo "Linux"
  sudo apt-get update --yes
  sudo apt-get install -y curl gcc g++ eza ripgrep python3-pip python3-venv python3-pynvim \
    xclip fd-find vim tmux unzip fontconfig lazygit gh

  # Swap Caps Lock and Escape system-wide with keyd. /etc is root-owned, so the
  # config is copied rather than symlinked. Debian/Ubuntu name the binary keyd.rvaiya.
  if apt-cache show keyd &>/dev/null; then
    sudo apt-get install -y keyd
    sudo mkdir -p /etc/keyd
    sudo cp keyd/default.conf /etc/keyd/default.conf
    sudo systemctl enable --now keyd
    sudo keyd.rvaiya reload || sudo systemctl restart keyd
  else
    echo "WARNING: keyd not in apt on this release; Caps Lock/Escape swap not configured" >&2
  fi

  # Never suspend or hibernate. Masking the systemd targets blocks every trigger (idle,
  # lid close, power key, GUI); the GNOME settings only keep the UI from offering it.
  sudo systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
  if command_exists gsettings && [ -n "$DBUS_SESSION_BUS_ADDRESS" ]; then
    gsettings set org.gnome.settings-daemon.plugins.power sleep-inactive-ac-type 'nothing' || true
    gsettings set org.gnome.settings-daemon.plugins.power sleep-inactive-battery-type 'nothing' || true
  fi

  # Tailscale from its official apt repo. Login is interactive, so run `sudo tailscale up` afterwards.
  if ! command_exists tailscale; then
    TS_CODENAME="$(. /etc/os-release && echo "$VERSION_CODENAME")"
    TS_REPO="https://pkgs.tailscale.com/stable/ubuntu/${TS_CODENAME}"
    if curl -fsSL "${TS_REPO}.noarmor.gpg" | sudo tee /usr/share/keyrings/tailscale-archive-keyring.gpg >/dev/null \
      && curl -fsSL "${TS_REPO}.tailscale-keyring.list" | sudo tee /etc/apt/sources.list.d/tailscale.list >/dev/null; then
      sudo apt-get update --yes
      sudo apt-get install -y tailscale
      echo "Tailscale installed; run: sudo tailscale up"
    else
      echo "WARNING: no Tailscale apt repo for ${TS_CODENAME}; see https://tailscale.com/download/linux" >&2
    fi
  fi

  # Ghostty is in Ubuntu's universe repo from 26.04 onward; skip quietly elsewhere
  if ! command_exists ghostty; then
    if apt-cache show ghostty &>/dev/null; then
      sudo apt-get install -y ghostty
    else
      echo "WARNING: ghostty not in apt on this release; see https://ghostty.org/docs/install/binary" >&2
    fi
  fi

  if ! command_exists zoxide; then
    curl -sSfL https://raw.githubusercontent.com/ajeetdsouza/zoxide/main/install.sh | sh
  fi

  # --keep leaves ~/.zshrc alone; the installer sources it afterwards, which clones the plug plugins
  if [ ! -d "${XDG_DATA_HOME:-$HOME/.local/share}/zap" ]; then
    zsh zap/zap-install.zsh --branch release-v1 --keep true
  fi

  ./fonts/install.sh

  if ! command_exists nvim; then
    case "$(uname -m)" in
      aarch64|arm64) NVIM_ARCH=arm64 ;;
      *) NVIM_ARCH=x86_64 ;;
    esac
    NVIM_TMP="$(mktemp -d)"
    curl -fLo "$NVIM_TMP/nvim.tar.gz" "https://github.com/neovim/neovim/releases/latest/download/nvim-linux-${NVIM_ARCH}.tar.gz"
    sudo rm -rf "/opt/nvim-linux-${NVIM_ARCH}"
    sudo tar -C /opt -xzf "$NVIM_TMP/nvim.tar.gz"
    sudo ln -sf "/opt/nvim-linux-${NVIM_ARCH}/bin/nvim" /usr/local/bin/nvim
    rm -rf "$NVIM_TMP"
  fi

  curl -fLo ~/.vim/autoload/plug.vim --create-dirs \
    https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim

  if command_exists gh && gh auth status &>/dev/null; then
    gh extension install github/gh-copilot || true
  fi
  ;;
'FreeBSD')
	echo "FreeBSD"
	;;
'WindowsNT')
	echo "Windows"
	;;
'Darwin')
	echo "Is Mac"
  if command_exists zap ; then
    echo "zap already installed"
  else
    mv ~/.zshrc ~/.zshrc_tmp
    rm -rf $ZAP_DIR
    zsh zap/zap-install.zsh --branch release-v1 --keep true
    mv ~/.zshrc_tmp ~/.zshrc
  fi
	./fonts/install.sh
  # Ghostty quick terminal:
  # - config-darwin uses `global:option+space=toggle_quick_terminal`; `option`
  #   matters on macOS even though Ghostty prints it back as `alt`.
  # - Ghostty must be enabled in System Settings -> Privacy & Security ->
  #   Accessibility so the global shortcut works when another app is focused.
  # - This helper is not used by Ghostty's native keybind, but keep it executable
  #   for manual testing or if we later bind the shortcut through another tool.
  chmod +x ghostty/ghostty-toggle-macos.sh
  echo "Ghostty quick terminal helper installed at ~/.local/bin/ghostty-toggle-macos.sh"
  # setup copilot extension
  gh extension install github/gh-copilot
  curl -fsSL https://bun.com/install | bash
  if ! command_exists lms; then
    curl -fsSL https://lmstudio.ai/install.sh | bash
  fi
  # Local LLM inference via llama.cpp (Apple Silicon Macs only; never Linux or Intel)
  if [[ "$(uname -m)" == "arm64" ]] && ! command_exists llama-server; then
    HOMEBREW_NO_ASK=1 brew install llama.cpp
  fi
	;;
'SunOS')
	echo "SunOS"
	;;
'AIX') ;;
*) ;;
esac
