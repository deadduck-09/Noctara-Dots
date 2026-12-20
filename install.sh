#!/usr/bin/env bash

# ==============================================================================
# Noctara-Dots Installer
# Target: Arch Linux (Noctalia Rice)
# Repo: https://github.com/deadduck-09/Noctara-Dots
# ==============================================================================

set -Eeuo pipefail
IFS=$'\n\t'

START_TIME=$(date +%s)
readonly START_TIME

readonly VERSION="3.3.0"
readonly AUTHOR="Gigi"
readonly LOG_DIR="$HOME/.cache/noctara-dots"
readonly LOG_FILE="$LOG_DIR/install.log"
TIMESTAMP=$(date +%Y-%m-%d-%H%M%S)
readonly TIMESTAMP
readonly BACKUP_DIR="$HOME/.config-backup-$TIMESTAMP"

readonly NC='\033[0m'
readonly BOLD='\033[1m'
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[0;33m'
readonly BLUE='\033[0;34m'
readonly PURPLE='\033[0;35m'
readonly CYAN='\033[0;36m'

# --- Order matters for these guys ---
readonly PREFERRED_ORDER=(
    "niri"
    "hypr"
    "mango"
    "noctalia"
    "kitty"
    "waybar"
    "mpd"
    "mpv"
    "fastfetch"
    "yazi"
    "rmpc"
)

# --- Window managers: config dir -> binaries that prove the WM is installed ---
# The config is ONLY deployed if one of these binaries exists on the system.
# The installer never installs a WM for you. To support another WM, add a line.
declare -A WM_BINARIES=(
    ["niri"]="niri"
    ["hypr"]="Hyprland hyprland"
    ["mango"]="mango mangowc"
)

# --- Regular programs: config dir -> binary / package ---
# Only modules listed here get checked and installed. Anything else in configs/
# (gtk, fonts, etc.) is just copied, never treated as a package name.
declare -A BINARY_MAP=(
    ["nvim"]="nvim"
    ["kitty"]="kitty"
    ["waybar"]="waybar"
    ["fastfetch"]="fastfetch"
    ["mpv"]="mpv"
    ["mpd"]="mpd"
    ["noctalia"]="noctalia"
    ["rmpc"]="rmpc"
    ["yazi"]="yazi"
)

declare -A PACKAGE_MAP=(
    ["nvim"]="neovim"
    ["kitty"]="kitty"
    ["waybar"]="waybar"
    ["fastfetch"]="fastfetch"
    ["mpv"]="mpv"
    ["mpd"]="mpd"
    ["noctalia"]="noctalia-git"
    ["rmpc"]="rmpc"
    ["yazi"]="yazi"
)

CURRENT_STEP=0
TOTAL_STEPS=10

INSTALLED_CONFIGS=()
SKIPPED_CONFIGS=()
FAILED_CONFIGS=()
INSTALLED_PACKAGES=()
ALREADY_PRESENT_PACKAGES=()
FAILED_PACKAGES=()
MISSING_PKGS=()

AUR_HELPER=""
DRY_RUN=false
HAS_INTERNET=true

# ==============================================================================
# 1. Setup, logging, error handling
# ==============================================================================

mkdir -p "$LOG_DIR"
echo "=== Noctara Installer woke up at $(date) ===" > "$LOG_FILE"

log_to_file() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] [$1] $2" >> "$LOG_FILE"
}

# Records exactly which line/command killed the script (set -E makes it work
# inside functions too).
err_handler() {
    local code=$1 line=$2 cmd=$3
    log_to_file "ERR" "exit $code at line $line: $cmd"
}
trap 'err_handler $? $LINENO "$BASH_COMMAND"' ERR

cleanup_handler() {
    local exit_code=$?
    if [ "$exit_code" -ne 0 ] && [ "$exit_code" -ne 130 ]; then
        echo -e "\n\n${RED}${BOLD}❌ Script died. Last log lines:${NC}" >&2
        tail -n 5 "$LOG_FILE" >&2 || true
        echo -e "${RED}Full log: $LOG_FILE${NC}" >&2
        log_to_file "FATAL" "Script exited with code $exit_code"
    fi
    exit "$exit_code"
}
trap cleanup_handler EXIT
trap 'exit 130' SIGINT SIGTERM

# ==============================================================================
# 2. UI
# ==============================================================================

print_banner() {
    clear
    echo -e "${PURPLE}"
    echo '███╗   ██╗ ██████╗  ██████╗████████╗ █████╗ ██████╗  █████╗ '
    echo '████╗  ██║██╔═══██╗██╔════╝╚══██╔══╝██╔══██╗██╔══██╗██╔══██╗'
    echo '██╔██╗ ██║██║   ██║██║        ██║   ███████║██████╔╝███████║'
    echo '██║╚██╗██║██║   ██║██║        ██║   ██╔══██║██╔══██╗██╔══██║'
    echo '██║ ╚████║╚██████╔╝╚██████╗   ██║   ██║  ██║██║  ██║██║  ██║'
    echo '╚═╝  ╚═══╝ ╚═════╝  ╚═════╝   ╚═╝   ╚═╝  ╚═╝╚═╝  ╚═╝╚═╝  ╚═╝'
    echo -e "${NC}"
    echo -e "  ${BOLD}Version:${NC} ${YELLOW}$VERSION${NC} | ${BOLD}Chef:${NC} ${YELLOW}$AUTHOR${NC} | ${BOLD}Log:${NC} ${BLUE}$LOG_FILE${NC}"
    echo -e "───────────────────────────────────────────────────────────────────\n"
}

# Pure-bash bar (the old `tr ' ' '█'` trick mangles multibyte characters)
render_progress() {
    local percent=$1
    local width=30
    local filled=$(( percent * width / 100 ))
    local bar="" i
    for (( i = 0; i < width; i++ )); do
        if (( i < filled )); then bar+="█"; else bar+="░"; fi
    done
    printf "  Progress: [%s] %d%%\n\n" "$bar" "$percent" >&2
}

log_step() {
    CURRENT_STEP=$(( CURRENT_STEP + 1 ))
    local title="$1"
    local pct=$(( (CURRENT_STEP * 100) / TOTAL_STEPS ))

    echo -e "\n${BLUE}${BOLD}───────────────────────────────────────────────────────────────────${NC}" >&2
    echo -e "${BLUE}${BOLD}[$CURRENT_STEP/$TOTAL_STEPS] $title${NC}" >&2
    echo -e "${BLUE}${BOLD}───────────────────────────────────────────────────────────────────${NC}" >&2
    render_progress "$pct"
    log_to_file "STEP" "Now doing: $title"
}

log_success() { echo -e "  ${GREEN}✔${NC} $1" >&2; log_to_file "SUCCESS" "$1"; }
log_fail()    { echo -e "  ${RED}❌${NC} $1" >&2; log_to_file "ERROR" "$1"; }
log_info()    { echo -e "  ${CYAN}ℹ${NC} $1" >&2; log_to_file "INFO" "$1"; }
log_warn()    { echo -e "  ${YELLOW}⚠${NC} $1" >&2; log_to_file "WARN" "$1"; }

# ==============================================================================
# 3. Environment checks & module discovery
# ==============================================================================

verify_environment() {
    if [ ! -d "configs" ]; then
        log_fail "Run this script from inside the git repository (no configs/ here)."
        exit 1
    fi
    if [ ! -f /etc/arch-release ]; then
        log_fail "No Arch? No rice. This needs Arch Linux."
        exit 1
    fi
}

probe_network() {
    if { true > "/dev/tcp/1.1.1.1/53"; } &>/dev/null || \
       { true > "/dev/tcp/8.8.8.8/53"; } &>/dev/null; then
        HAS_INTERNET=true
        log_to_file "NETWORK" "Online"
    else
        HAS_INTERNET=false
        log_to_file "NETWORK" "Offline"
    fi
}

# Every directory under configs/, preferred ones first.
get_discovered_modules() {
    local modules=() item entry base known seen
    for item in "${PREFERRED_ORDER[@]}"; do
        if [ -d "configs/$item" ]; then modules+=("$item"); fi
    done
    for entry in configs/*; do
        [ -d "$entry" ] || continue
        base="${entry##*/}"
        seen=false
        for known in "${modules[@]}"; do
            if [[ "$known" == "$base" ]]; then seen=true; break; fi
        done
        if ! $seen; then modules+=("$base"); fi
    done
    if [ ${#modules[@]} -gt 0 ]; then printf '%s\n' "${modules[@]}"; fi
}

is_wm_module() { [[ -n "${WM_BINARIES[$1]+x}" ]]; }

wm_installed() {
    local bins bin
    IFS=' ' read -ra bins <<< "${WM_BINARIES[$1]}"
    for bin in "${bins[@]}"; do
        if command -v "$bin" &>/dev/null; then return 0; fi
    done
    return 1
}

# Discovered modules MINUS window managers that aren't installed.
# (fish is excluded too: the shell phase deploys it only if you pick Fish.)
get_deployable_modules() {
    local mod
    while IFS= read -r mod; do
        if [ -z "$mod" ]; then continue; fi
        if [[ "$mod" == "fish" ]]; then continue; fi
        if is_wm_module "$mod" && ! wm_installed "$mod"; then continue; fi
        printf '%s\n' "$mod"
    done < <(get_discovered_modules)
}

# ==============================================================================
# 4. Package helpers
# ==============================================================================

install_aur_helper() {
    log_info "No AUR helper found. Installing 'yay-bin'..."

    if $DRY_RUN; then
        log_info "Dry Run: Would install git, base-devel, and build yay."
        return 0
    fi
    if ! $HAS_INTERNET; then
        log_fail "No internet. Cannot install an AUR helper."
        return 1
    fi
    if ! sudo pacman -S --needed --noconfirm git base-devel 2>>"$LOG_FILE"; then
        log_fail "Failed to install git/base-devel."
        return 1
    fi

    local build_dir
    build_dir=$(mktemp -d)
    if git clone https://aur.archlinux.org/yay-bin.git "$build_dir" >>"$LOG_FILE" 2>&1 \
       && (cd "$build_dir" && makepkg -si --noconfirm) >>"$LOG_FILE" 2>&1; then
        rm -rf "$build_dir"
        log_success "'yay' installed."
        INSTALLED_PACKAGES+=("yay")
        return 0
    fi
    rm -rf "$build_dir"
    log_fail "Failed to build 'yay'. See log."
    return 1
}

# Sets the global AUR_HELPER (no subshell, so state isn't lost).
ensure_aur_helper() {
    if [ -n "$AUR_HELPER" ]; then return 0; fi
    if command -v yay &>/dev/null; then
        AUR_HELPER="yay"
    elif command -v paru &>/dev/null; then
        AUR_HELPER="paru"
    elif install_aur_helper; then
        AUR_HELPER="yay"
    else
        return 1
    fi
    return 0
}

# Official repos first, AUR as fallback. Returns 0/1 and never kills the script.
install_pkg() {
    local pkg="$1"
    if sudo pacman -S --needed --noconfirm "$pkg" 2>>"$LOG_FILE"; then
        return 0
    fi
    if ensure_aur_helper && "$AUR_HELPER" -S --needed --noconfirm "$pkg" 2>>"$LOG_FILE"; then
        return 0
    fi
    return 1
}

# ==============================================================================
# 5. Phases
# ==============================================================================

phase_validate_env() {
    log_step "Detecting Window Managers"
    local mod found=0

    while IFS= read -r mod; do
        if [ -z "$mod" ]; then continue; fi
        if ! is_wm_module "$mod"; then continue; fi
        if wm_installed "$mod"; then
            log_success "Found WM: $mod (config will be installed)"
            found=$(( found + 1 ))
        else
            log_warn "WM not installed: $mod (config will be skipped)"
            SKIPPED_CONFIGS+=("$mod")
        fi
    done < <(get_discovered_modules)

    if [ "$found" -eq 0 ]; then
        log_warn "None of the supported window managers are installed."
        log_warn "Only non-WM configs will be deployed."
    fi
}

phase_build_noctalia() {
    log_step "Checking for Noctalia Shell"
    if command -v noctalia &>/dev/null; then
        log_success "Noctalia is already installed."
        ALREADY_PRESENT_PACKAGES+=("noctalia-git")
        return
    fi

    log_warn "Noctalia shell is missing."
    if $DRY_RUN; then log_info "Dry Run: Skipping the Noctalia build."; return; fi
    if ! $HAS_INTERNET; then
        log_fail "No internet, can't build Noctalia. Aborting."
        exit 1
    fi
    if ! ensure_aur_helper; then
        log_fail "No AUR helper available. Aborting."
        exit 1
    fi

    log_info "Asking $AUR_HELPER for noctalia-git..."
    if "$AUR_HELPER" -S --needed --noconfirm noctalia-git 2>>"$LOG_FILE"; then
        log_success "Noctalia installed."
        INSTALLED_PACKAGES+=("noctalia-git")
    else
        log_fail "Noctalia install failed."
        exit 1
    fi
}

phase_system_refresh() {
    log_step "Updating Your System"
    if $DRY_RUN; then log_info "Dry Run: Skipping system updates."; return; fi
    if ! $HAS_INTERNET; then
        log_warn "Offline. Skipping pacman update."
        return
    fi

    local choice
    read -rp "  Run a pacman upgrade first? [Y/n]: " choice
    choice=${choice:-Y}
    if [[ "$choice" =~ ^[Yy]$ ]]; then
        log_info "Running pacman -Syu..."
        if sudo pacman -Syu --noconfirm; then
            log_success "System updated."
        else
            # Not fatal: --noconfirm answers "no" to conflict prompts, which
            # makes -Syu fail on perfectly fixable things.
            log_warn "pacman -Syu failed (see output above). Continuing without a full upgrade."
            log_warn "Fix it manually afterwards: sudo pacman -Syu"
        fi
    else
        log_info "Skipping system update."
    fi
}

# Fills MISSING_PKGS with programs (not WMs) that deployable configs need.
phase_inspect_dependencies() {
    log_step "Checking Your Installed Programs"
    MISSING_PKGS=()
    local mod check_cmd target_pkg

    while IFS= read -r mod; do
        if [ -z "$mod" ]; then continue; fi
        if is_wm_module "$mod"; then continue; fi                 # WMs are never installed by us
        if [[ -z "${PACKAGE_MAP[$mod]+x}" ]]; then continue; fi   # plain config dir, no package

        check_cmd="${BINARY_MAP[$mod]:-$mod}"
        target_pkg="${PACKAGE_MAP[$mod]}"

        if command -v "$check_cmd" &>/dev/null; then
            log_success "Found: $mod"
            ALREADY_PRESENT_PACKAGES+=("$target_pkg")
        else
            log_warn "Missing: $mod (package: $target_pkg)"
            MISSING_PKGS+=("$target_pkg")
        fi
    done < <(get_deployable_modules)
}

phase_resolve_dependencies() {
    log_step "Installing The Missing Stuff"
    if $DRY_RUN; then log_info "Dry Run: Not installing anything."; return; fi
    if ! $HAS_INTERNET; then log_warn "No internet, skipping package installs."; return; fi

    if [ ${#MISSING_PKGS[@]} -eq 0 ]; then
        log_success "Nothing missing. Nice."
        return
    fi

    echo -e "  Missing packages: ${YELLOW}${MISSING_PKGS[*]}${NC}" >&2
    local choice pkg
    read -rp "  Install them now? [Y/n]: " choice
    choice=${choice:-Y}
    if [[ ! "$choice" =~ ^[Yy]$ ]]; then
        log_warn "Skipped package installs. Some configs may not work."
        return
    fi

    for pkg in "${MISSING_PKGS[@]}"; do
        log_info "Installing: $pkg"
        if install_pkg "$pkg"; then
            log_success "Installed: $pkg"
            INSTALLED_PACKAGES+=("$pkg")
        else
            log_fail "Could not install $pkg. Install it manually."
            FAILED_PACKAGES+=("$pkg")
        fi
    done
}

phase_execute_backup() {
    log_step "Backing Up Your Old Configs"
    if $DRY_RUN; then log_info "Dry Run: Not touching your files."; return; fi

    local to_backup=() mod
    while IFS= read -r mod; do
        if [ -z "$mod" ]; then continue; fi
        if [ -e "$HOME/.config/$mod" ]; then to_backup+=("$mod"); fi
    done < <(get_deployable_modules)

    local backup_local=false backup_pics=false
    if [ -d "local" ] && [ -e "$HOME/.local" ]; then backup_local=true; fi
    if [ -d "Pictures" ] && [ -e "$HOME/Pictures" ]; then backup_pics=true; fi

    if [ ${#to_backup[@]} -eq 0 ] && ! $backup_local && ! $backup_pics; then
        log_info "Nothing to back up."
        return
    fi

    mkdir -p "$BACKUP_DIR/.config" 2>>"$LOG_FILE" || { log_fail "Can't create backup dir."; exit 1; }

    for mod in "${to_backup[@]}"; do
        if cp -a "$HOME/.config/$mod" "$BACKUP_DIR/.config/" 2>>"$LOG_FILE"; then
            log_success "Backed up ~/.config/$mod"
        else
            log_fail "Failed to back up ~/.config/$mod"
        fi
    done
    if $backup_local; then
        if cp -a "$HOME/.local" "$BACKUP_DIR/.local" 2>>"$LOG_FILE"; then
            log_success "Backed up ~/.local"
        else
            log_fail "Failed to back up ~/.local"
        fi
    fi
    if $backup_pics; then
        if cp -a "$HOME/Pictures" "$BACKUP_DIR/Pictures" 2>>"$LOG_FILE"; then
            log_success "Backed up ~/Pictures"
        else
            log_fail "Failed to back up ~/Pictures"
        fi
    fi
}

phase_deploy_configs() {
    local interactive=$1
    log_step "Deploying The Rice 🍚"

    if ! $DRY_RUN; then mkdir -p "$HOME/.config" 2>>"$LOG_FILE"; fi

    local mod choice action tmp_dest final_dest
    while IFS= read -r mod; do
        if [ -z "$mod" ]; then continue; fi

        action=true
        if $interactive; then
            read -rp "  Install configs for [${mod}]? [Y/n]: " choice
            choice=${choice:-Y}
            if [[ ! "$choice" =~ ^[Yy]$ ]]; then action=false; fi
        fi

        if ! $action; then
            log_warn "Skipped: $mod"
            SKIPPED_CONFIGS+=("$mod")
            continue
        fi

        if $DRY_RUN; then
            log_info "Dry Run: Would install: $mod"
            INSTALLED_CONFIGS+=("$mod")
            continue
        fi

        tmp_dest="$HOME/.config/.$mod.tmp.$TIMESTAMP"
        final_dest="$HOME/.config/$mod"
        rm -rf "$tmp_dest"
        if cp -r "configs/$mod" "$tmp_dest" 2>>"$LOG_FILE" \
           && { [ ! -e "$final_dest" ] || rm -rf "$final_dest" 2>>"$LOG_FILE"; } \
           && mv "$tmp_dest" "$final_dest" 2>>"$LOG_FILE"; then
            log_success "Riced out: $mod"
            INSTALLED_CONFIGS+=("$mod")
        else
            log_fail "Failed to install config: $mod"
            FAILED_CONFIGS+=("$mod")
            rm -rf "$tmp_dest"
        fi
    done < <(get_deployable_modules)

    if [ -d "local" ]; then
        if $DRY_RUN; then
            log_info "Dry Run: Would copy local/ -> ~/.local/"
        else
            mkdir -p "$HOME/.local"
            if cp -a local/. "$HOME/.local/" 2>>"$LOG_FILE"; then
                log_success "Copied local/ -> ~/.local/"
            else
                log_fail "Failed to copy local/"
            fi
        fi
    fi

    if [ -d "Pictures" ]; then
        if $DRY_RUN; then
            log_info "Dry Run: Would copy Pictures/ -> ~/Pictures/"
        else
            mkdir -p "$HOME/Pictures"
            if cp -a Pictures/. "$HOME/Pictures/" 2>>"$LOG_FILE"; then
                log_success "Copied Pictures/ -> ~/Pictures/"
            else
                log_fail "Failed to copy Pictures/"
            fi
        fi
    fi
}

phase_install_shell_config() {
    log_step "Terminal Makeover Time"

    echo -e "  ${BOLD}Pick your shell:${NC}"
    echo -e "  ${GREEN}[1]${NC} Zsh + Powerlevel10k"
    echo -e "  ${GREEN}[2]${NC} Fish + Starship"
    echo -e "  ${YELLOW}[3]${NC} Leave my shell alone"
    echo -e "───────────────────────────────────────────────────────────────────"
    local shell_choice
    read -rp "Selection [1-3]: " shell_choice

    if [[ "$shell_choice" == "3" ]]; then
        log_info "Keeping your shell as is."
        return
    fi
    if $DRY_RUN; then
        log_info "Dry Run: Not touching shell configs."
        return
    fi

    local dep target_shell

    if [[ "$shell_choice" == "1" ]]; then
        for dep in zsh git curl; do
            if ! command -v "$dep" &>/dev/null; then
                install_pkg "$dep" || { log_fail "Could not install $dep"; exit 1; }
            fi
        done

        if [ ! -d "$HOME/.oh-my-zsh" ]; then
            if ! $HAS_INTERNET; then log_fail "No internet. Can't download Oh My Zsh."; exit 1; fi
            log_info "Installing Oh My Zsh..."
            curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh > "$LOG_DIR/omz-install.sh"
            sh "$LOG_DIR/omz-install.sh" --unattended --keep-zshrc >>"$LOG_FILE" 2>&1
        fi

        local p10k_dest="$HOME/.oh-my-zsh/custom/themes/powerlevel10k"
        if [ ! -d "$p10k_dest" ]; then
            log_info "Cloning Powerlevel10k..."
            git clone --depth=1 https://github.com/romkatv/powerlevel10k.git "$p10k_dest" >>"$LOG_FILE" 2>&1
        fi

        local pl
        declare -A urls=(
            ["zsh-autosuggestions"]="https://github.com/zsh-users/zsh-autosuggestions"
            ["zsh-syntax-highlighting"]="https://github.com/zsh-users/zsh-syntax-highlighting"
        )
        for pl in zsh-autosuggestions zsh-syntax-highlighting; do
            if [ ! -d "$HOME/.oh-my-zsh/custom/plugins/$pl" ]; then
                log_info "Cloning plugin: $pl"
                git clone --depth=1 "${urls[$pl]}" "$HOME/.oh-my-zsh/custom/plugins/$pl" >>"$LOG_FILE" 2>&1
            fi
        done

        local f
        for f in ".zshrc" ".p10k.zsh"; do
            if [ -f "home/$f" ]; then
                if [ -f "$HOME/$f" ]; then mv "$HOME/$f" "$HOME/$f.backup"; fi
                cp -f "home/$f" "$HOME/$f"
                log_success "Applied: ~/$f"
            fi
        done

        target_shell=$(command -v zsh 2>/dev/null || echo "/usr/bin/zsh")
        log_info "Changing default shell to Zsh..."
        sudo chsh -s "$target_shell" "$USER" </dev/null >>"$LOG_FILE" 2>&1 || log_warn "chsh failed. Run: chsh -s $target_shell"

    elif [[ "$shell_choice" == "2" ]]; then
        for dep in fish starship; do
            if ! command -v "$dep" &>/dev/null; then
                install_pkg "$dep" || { log_fail "Could not install $dep"; exit 1; }
            fi
        done

        if [ -d "configs/fish" ]; then
            if [ -e "$HOME/.config/fish" ] && [ ! -d "$BACKUP_DIR/.config/fish" ]; then
                mkdir -p "$BACKUP_DIR/.config"
                cp -a "$HOME/.config/fish" "$BACKUP_DIR/.config/" 2>>"$LOG_FILE" || true
            fi
            rm -rf "$HOME/.config/fish"
            cp -r configs/fish "$HOME/.config/" 2>>"$LOG_FILE"
            log_success "Fish config installed."
        fi
        if [ -f "configs/starship.toml" ]; then
            cp -f configs/starship.toml "$HOME/.config/starship.toml" 2>>"$LOG_FILE"
            log_success "Starship config installed."
        fi

        target_shell=$(command -v fish 2>/dev/null || echo "/usr/bin/fish")
        log_info "Changing default shell to Fish..."
        sudo chsh -s "$target_shell" "$USER" </dev/null >>"$LOG_FILE" 2>&1 || log_warn "chsh failed. Run: chsh -s $target_shell"
    else
        log_fail "That wasn't one of the options."
        exit 1
    fi

    log_success "Shell setup done."
}

phase_signal_environments() {
    log_step "Telling Apps to Refresh"
    if $DRY_RUN; then log_info "Dry Run: Skipping live reloads."; return; fi

    if pgrep -x "kitty" &>/dev/null; then
        if killall -USR1 kitty 2>/dev/null; then log_success "Kitty reloaded."; fi
    fi
    if pgrep -x "waybar" &>/dev/null; then
        if killall -SIGUSR2 waybar 2>/dev/null; then log_success "Waybar reloaded."; fi
    fi
}

phase_compile_summary() {
    log_step "How'd We Do?"
    local elapsed=$(( $(date +%s) - START_TIME ))

    echo -e "  ${BOLD}✓ Installed:${NC}          ${GREEN}${INSTALLED_PACKAGES[*]:-Nothing}${NC}"
    echo -e "  ${BOLD}✓ Already had:${NC}        ${CYAN}${ALREADY_PRESENT_PACKAGES[*]:-Nothing}${NC}"
    echo -e "  ${BOLD}✓ Failed installs:${NC}    ${RED}${FAILED_PACKAGES[*]:-None}${NC}"
    echo -e "  ${BOLD}✓ Riced configs:${NC}      ${GREEN}${INSTALLED_CONFIGS[*]:-None}${NC}"
    echo -e "  ${BOLD}✓ Skipped configs:${NC}    ${YELLOW}${SKIPPED_CONFIGS[*]:-None}${NC}"
    echo -e "  ${BOLD}✓ Broken configs:${NC}     ${RED}${FAILED_CONFIGS[*]:-None}${NC}"

    if [ -d "$BACKUP_DIR" ]; then
        echo -e "  ${BOLD}✓ Old stuff is at:${NC}    ${PURPLE}$BACKUP_DIR${NC}"
    fi
    echo -e "  ${BOLD}✓ Log:${NC}                ${BLUE}$LOG_FILE${NC}"
    echo -e "  ${BOLD}✓ Time:${NC}               ${YELLOW}${elapsed}s${NC}"
    echo -e "${BLUE}───────────────────────────────────────────────────────────────────${NC}"
}

# ==============================================================================
# 6. Restore
# ==============================================================================

execute_restore_operation() {
    TOTAL_STEPS=1
    log_step "Emergency Rollback Mode"

    local backups=() dir
    for dir in "$HOME"/.config-backup-*; do
        if [ -d "$dir" ]; then backups+=("$dir"); fi
    done

    if [ ${#backups[@]} -eq 0 ]; then
        log_fail "No backups found."
        return
    fi

    echo -e "\n  ${BOLD}Available backups:${NC}"
    local i
    for i in "${!backups[@]}"; do
        echo -e "  ${GREEN}[$((i+1))]${NC} $(basename "${backups[$i]}")"
    done
    echo -e "  ${RED}[c]${NC} Cancel"

    local choice
    read -rp "Which backup do you want back? " choice
    if [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le "${#backups[@]}" ]; then
        local target_dir="${backups[$((choice - 1))]}"
        log_info "Restoring from: $target_dir"

        if [ -d "$target_dir/.config" ]; then
            mkdir -p "$HOME/.config"
            cp -a "$target_dir/.config/." "$HOME/.config/" 2>>"$LOG_FILE"
            log_success "Restored ~/.config items."
        fi
        if [ -d "$target_dir/.local" ]; then
            mkdir -p "$HOME/.local"
            cp -a "$target_dir/.local/." "$HOME/.local/" 2>>"$LOG_FILE"
            log_success "Restored ~/.local items."
        fi
        if [ -d "$target_dir/Pictures" ]; then
            mkdir -p "$HOME/Pictures"
            cp -a "$target_dir/Pictures/." "$HOME/Pictures/" 2>>"$LOG_FILE"
            log_success "Restored ~/Pictures items."
        fi
        log_success "Rollback finished."
    else
        log_info "Cancelled."
    fi
}

# ==============================================================================
# 7. Main
# ==============================================================================

run_orchestrated_installer() {
    local interactive=$1
    phase_validate_env
    phase_build_noctalia
    phase_system_refresh
    phase_inspect_dependencies
    phase_resolve_dependencies
    phase_execute_backup
    phase_deploy_configs "$interactive"
    phase_install_shell_config
    phase_signal_environments
    phase_compile_summary

    echo -e "\n${GREEN}═══════════════════════════════════════════════════════════════════${NC}"
    echo -e "${GREEN}${BOLD}                    All Done! The Rice is Served.                    ${NC}"
    echo -e "${GREEN}          Log out and log back in to see the magic happen.          ${NC}"
    echo -e "${GREEN}                      Enjoy Noctara-Dots 🌿                         ${NC}"
    echo -e "${GREEN}═══════════════════════════════════════════════════════════════════${NC}\n"
}

main() {
    verify_environment
    probe_network
    print_banner

    echo -e "  ${BOLD}What are we doing today?${NC}"
    echo -e "  ${GREEN}[1]${NC} Full Auto-Install"
    echo -e "  ${GREEN}[2]${NC} Interactive Mode"
    echo -e "  ${YELLOW}[3]${NC} Restore Backup"
    echo -e "  ${CYAN}[4]${NC} Dry Run"
    echo -e "  ${RED}[5]${NC} Exit"
    echo -e "───────────────────────────────────────────────────────────────────"
    local menu_choice
    read -rp "Selection: " menu_choice

    case "$menu_choice" in
        1) DRY_RUN=false; run_orchestrated_installer false ;;
        2) DRY_RUN=false; run_orchestrated_installer true ;;
        3) execute_restore_operation ;;
        4)
            DRY_RUN=true
            log_warn "Dry run: nothing will be changed."
            run_orchestrated_installer false
            ;;
        5) echo -e "\nPeace out! 🌿"; exit 0 ;;
        *) log_fail "Invalid selection."; exit 1 ;;
    esac
}

main
