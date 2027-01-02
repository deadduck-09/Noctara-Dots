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

readonly VERSION="3.4.0"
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
    "umbriel"
    "noctalia"
    "kitty"
    "waybar"
    "mpd"
    "mpv"
    "fastfetch"
    "yazi"
    "rmpc"
    "luciole"
)

# --- Window managers: config dir -> binaries that prove the WM is installed ---
# The config is ONLY deployed if one of these binaries exists on the system.
# The installer never installs a WM for you. To support another WM, add a line.
declare -A WM_BINARIES=(
    ["niri"]="niri"
    ["hypr"]="Hyprland hyprland"
    ["mango"]="mango mangowc"
    ["umbriel"]="umbriel"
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
    ["luciole"]="luciole"
    ["sonora"]="sonora"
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
    ["luciole"]="luciole"
    ["sonora"]="sonora-bin"
)

CURRENT_STEP=0
TOTAL_STEPS=11

INSTALLED_CONFIGS=()
SKIPPED_CONFIGS=()
FAILED_CONFIGS=()
INSTALLED_PACKAGES=()
ALREADY_PRESENT_PACKAGES=()
FAILED_PACKAGES=()
MISSING_PKGS=()

AUR_HELPER=""
DRY_RUN=false
AUTO=false
SUDO_PID=""
HAS_INTERNET=true

# ==============================================================================
# 1. Setup, logging, error handling
# ==============================================================================

mkdir -p "$LOG_DIR"
echo "=== Noctara Installer woke up at $(date) ===" >> "$LOG_FILE"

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
    if [ -n "$SUDO_PID" ]; then kill "$SUDO_PID" 2>/dev/null || true; fi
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
    clear 2>/dev/null || true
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
    # Works from any folder: always run from where this script lives.
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
    if [ "$(id -u)" -eq 0 ]; then
        log_fail "Run as your normal user, without sudo. It will ask for the password itself."
        exit 1
    fi
    if [ ! -d "configs" ]; then
        log_fail "Put this script inside the git repository (no configs/ here)."
        exit 1
    fi
    if [ ! -f /etc/arch-release ]; then
        log_fail "No Arch? No rice. This needs Arch Linux."
        exit 1
    fi
}

probe_network() {
    # Test over HTTPS (what downloads use); some networks block direct DNS.
    local url
    HAS_INTERNET=false
    for url in https://archlinux.org https://github.com; do
        if curl -sI --max-time 10 -o /dev/null "$url"; then HAS_INTERNET=true; break; fi
    done
    log_to_file "NETWORK" "Online=$HAS_INTERNET"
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
# 4. Prompt and file helpers
# ==============================================================================

# Yes/no question, default yes. Full Auto answers it by itself.
confirm() {
    if $AUTO; then return 0; fi
    local reply
    read -rp "  $1 [Y/n]: " reply </dev/tty
    [[ "${reply:-Y}" =~ ^[Yy]$ ]]
}

# Ask for the sudo password once, then keep it fresh until the script exits.
keep_sudo_alive() {
    sudo -v
    ( while sleep 50; do sudo -n -v 2>/dev/null || exit; done ) &
    SUDO_PID=$!
}

# Copy one file into $HOME, backing up only what actually gets overwritten.
deploy_file() {
    local src=$1 dest=$2 saved
    if [[ -e "$dest" || -L "$dest" ]]; then
        if cmp -s "$src" "$dest"; then return 0; fi
        saved="$BACKUP_DIR/${dest#"$HOME"/}"
        mkdir -p "${saved%/*}" && cp -aT "$dest" "$saved" || return 1
    fi
    mkdir -p "${dest%/*}" && cp -aT --remove-destination "$src" "$dest"
}

# Merge a folder into another. Files that aren't in the repo are left alone.
deploy_tree() {
    local src=$1 dest=$2 file failed=0
    while IFS= read -r -d '' file; do
        deploy_file "$file" "$dest/${file#"$src"/}" 2>>"$LOG_FILE" || failed=1
    done < <(find "$src" \( -type f -o -type l \) -print0)
    return "$failed"
}

# ==============================================================================
# 5. Package helpers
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
        return
    fi

    log_warn "Noctalia shell is missing."
    if $DRY_RUN; then log_info "Dry Run: Skipping the Noctalia build."; return; fi
    if ! $HAS_INTERNET; then
        log_fail "No internet, can't build Noctalia."
        FAILED_PACKAGES+=("noctalia-git"); return 0
    fi
    if ! ensure_aur_helper; then
        log_fail "No AUR helper available."
        FAILED_PACKAGES+=("noctalia-git"); return 0
    fi

    log_info "Asking $AUR_HELPER for noctalia-git..."
    if "$AUR_HELPER" -S --needed --noconfirm noctalia-git 2>>"$LOG_FILE"; then
        log_success "Noctalia installed."
        INSTALLED_PACKAGES+=("noctalia-git")
    else
        log_fail "Noctalia install failed."
        FAILED_PACKAGES+=("noctalia-git")
    fi
}

phase_system_refresh() {
    log_step "Updating Your System"
    if $DRY_RUN; then log_info "Dry Run: Skipping system updates."; return; fi
    if ! $HAS_INTERNET; then log_warn "Offline. Skipping pacman update."; return; fi
    if ! confirm "Run a pacman upgrade first?"; then log_info "Skipping system update."; return; fi

    local flags=()
    if $AUTO; then flags=(--noconfirm); fi

    # A stale keyring is a common reason for the first update to fail.
    sudo pacman -Sy --needed --noconfirm archlinux-keyring 2>&1 | tee -a "$LOG_FILE" \
        || log_warn "Keyring refresh failed."

    if sudo pacman -Su "${flags[@]}" 2>&1 | tee -a "$LOG_FILE"; then
        log_success "System updated."
    else
        log_warn "System update failed. Later installs may fail too."
        log_warn "Fix it with: sudo pacman -Syu"
        FAILED_PACKAGES+=("system-update")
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
    local pkg
    if ! confirm "Install them now?"; then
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

# Noctara Walls isn't in any repo, so install the release file from GitHub.
# To update: change the version and checksum (sha256sum of the new file).
readonly WALLS_VERSION="1.1.0"
readonly WALLS_SHA256="64582cbfafb053934934e6e6f713dca48ea522a1c4a749a9cf2b4444bd7a21f1"

phase_install_noctara_walls() {
    log_step "Installing Noctara Walls"
    local file="noctara-walls-${WALLS_VERSION}-1-x86_64.pkg.tar.zst"
    local url="https://github.com/deadduck-09/noctara-walls/releases/download/v${WALLS_VERSION}/${file}"

    if [ "$(pacman -Q noctara-walls 2>/dev/null)" = "noctara-walls ${WALLS_VERSION}-1" ]; then
        log_success "Noctara Walls ${WALLS_VERSION} is already installed."
        ALREADY_PRESENT_PACKAGES+=("noctara-walls")
        return 0
    fi
    if $DRY_RUN; then log_info "Dry Run: Would install ${file}"; return 0; fi
    if ! $HAS_INTERNET; then log_warn "Offline. Skipping Noctara Walls."; return 0; fi
    if [ "$(uname -m)" != "x86_64" ]; then
        log_warn "Noctara Walls is only built for x86_64. Skipping."
        return 0
    fi

    local tmp
    tmp=$(mktemp -d)
    if curl -fL --retry 3 -o "$tmp/$file" "$url" 2>>"$LOG_FILE" \
       && echo "${WALLS_SHA256}  $tmp/$file" | sha256sum -c --status \
       && sudo pacman -U --needed --noconfirm "$tmp/$file" 2>>"$LOG_FILE"; then
        log_success "Noctara Walls installed."
        INSTALLED_PACKAGES+=("noctara-walls")
    else
        log_fail "Could not install Noctara Walls. See the log."
        FAILED_PACKAGES+=("noctara-walls")
    fi
    rm -rf "$tmp"
}

# Wallclock installs into ~/.local/bin from its newest GitHub release.
readonly WALLCLOCK_REPO="https://github.com/deadduck-09/Wallclock-rs"

# rembg powers the clock's depth mask. It is optional, so a failure is never fatal.
install_rembg() {
    if command -v rembg &>/dev/null || [ -x "$HOME/.local/bin/rembg" ]; then
        log_success "rembg is already installed."
        ALREADY_PRESENT_PACKAGES+=("rembg")
        return 0
    fi
    log_info "Installing rembg (a large download)..."
    if { command -v uv &>/dev/null || install_pkg uv; } \
        && uv tool install --python 3.13 "rembg[cpu,cli]" >>"$LOG_FILE" 2>&1; then
        log_success "rembg installed."
        INSTALLED_PACKAGES+=("rembg")
    else
        log_fail "Could not install rembg. The clock works, but without the depth mask."
        FAILED_PACKAGES+=("rembg")
    fi
}

phase_install_wallclock() {
    log_step "Installing Wallclock"
    local stamp="$LOG_DIR/wallclock.version" latest version name url tmp dep

    if $DRY_RUN; then log_info "Dry Run: Would install the latest Wallclock and rembg"; return 0; fi
    if ! $HAS_INTERNET; then log_warn "Offline. Skipping Wallclock."; return 0; fi
    if [ "$(uname -m)" != "x86_64" ]; then
        log_warn "Wallclock is only built for x86_64. Skipping."
        return 0
    fi

    for dep in libxkbcommon fontconfig; do
        pacman -Q "$dep" &>/dev/null || install_pkg "$dep" || log_warn "Install $dep manually."
    done

    # /releases/latest redirects to .../releases/tag/vX.Y.Z
    latest=$(curl -fsSL --retry 3 -o /dev/null -w '%{url_effective}' "$WALLCLOCK_REPO/releases/latest" 2>>"$LOG_FILE") || latest=""
    version="${latest##*/v}"
    name="wallclock-rs-${version}-x86_64-linux"
    url="$WALLCLOCK_REPO/releases/download/v${version}/${name}.tar.gz"

    if ! [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        log_fail "Could not find the latest Wallclock release."
        FAILED_PACKAGES+=("wallclock-rs")
    elif [ -x "$HOME/.local/bin/wallclock-rs" ] && [ "$(cat "$stamp" 2>/dev/null)" = "$version" ]; then
        log_success "Wallclock ${version} is already installed."
        ALREADY_PRESENT_PACKAGES+=("wallclock-rs")
    else
        tmp=$(mktemp -d)
        if curl -fL --retry 3 -o "$tmp/$name.tar.gz" "$url" 2>>"$LOG_FILE" \
            && curl -fL --retry 3 -o "$tmp/$name.tar.gz.sha256" "$url.sha256" 2>>"$LOG_FILE" \
            && (cd "$tmp" && sha256sum -c --status "$name.tar.gz.sha256") \
            && tar -xzf "$tmp/$name.tar.gz" -C "$tmp" 2>>"$LOG_FILE" \
            && "$tmp/$name/install.sh" >>"$LOG_FILE" 2>&1; then
            echo "$version" > "$stamp"
            log_success "Wallclock ${version} installed."
            INSTALLED_PACKAGES+=("wallclock-rs")
        else
            log_fail "Could not install Wallclock ${version}. See the log."
            FAILED_PACKAGES+=("wallclock-rs")
        fi
        rm -rf "$tmp"
    fi

    install_rembg
}

# Copies the Noctalia settings and queues a one-time plugin download for first login.
setup_noctalia() {
    local src="local/state/noctalia/settings.toml"
    if [ ! -f "$src" ]; then log_warn "$src missing, skipping."; return 0; fi
    if $DRY_RUN; then log_info "Dry Run: Would apply Noctalia settings and plugins."; return 0; fi

    local tmp hook="$HOME/.config/noctalia/zz-first-run.toml" run="$HOME/.local/bin/noctara-first-run"
    tmp=$(mktemp -d)
    sed "s|/home/gigi/|$HOME/|g" "$src" > "$tmp/settings.toml"
    cat > "$tmp/first-run" <<'EOF'
#!/usr/bin/env bash
# Runs once after Noctalia starts. Only enables plugins that Noctalia actually
# knows about and that are still disabled, then removes its own hook even if
# some optional plugins are missing from the configured sources.
log="$HOME/.cache/noctara-dots/first-run.log"
mkdir -p "$(dirname "$log")"
failed=0
known="$(noctalia msg plugins list 2>/dev/null || true)"

while read -r id; do
    line="$(printf '%s\n' "$known" | awk -v id="$id" '$1 == id { print; exit }')"
    [ -n "$line" ] || continue
    case "$line" in
        *" disabled"*) ;;
        *) continue ;;
    esac
    noctalia msg plugins enable "$id" >>"$log" 2>&1 || { echo "FAILED: $id" >>"$log"; failed=1; }
done < <(sed -n '/^\[plugins\]/,/^ *]/p' "$HOME/.local/state/noctalia/settings.toml" | grep -oE '"[^"]+/[^"]+"' | tr -d '"')

noctalia msg config-reload >>"$log" 2>&1 || true
rm -f "$HOME/.config/noctalia/zz-first-run.toml"
EOF
    chmod +x "$tmp/first-run"
    printf '[hooks]\nstarted = "%s"\n' "$run" > "$tmp/hook.toml"

    if deploy_file "$tmp/settings.toml" "$HOME/.local/state/noctalia/settings.toml" \
        && deploy_file "$tmp/first-run" "$run" && deploy_file "$tmp/hook.toml" "$hook"; then
        log_success "Noctalia settings applied. Plugins download on next login."
    else
        log_fail "Could not apply Noctalia settings."
        FAILED_CONFIGS+=("noctalia-settings")
    fi
    rm -rf "$tmp"
}

phase_deploy_configs() {
    local interactive=$1
    log_step "Deploying The Rice 🍚"

    local mod dir
    while IFS= read -r mod; do
        if [ -z "$mod" ]; then continue; fi
        if $interactive && ! confirm "Install configs for [${mod}]?"; then
            log_warn "Skipped: $mod"
            SKIPPED_CONFIGS+=("$mod")
            continue
        fi
        if $DRY_RUN; then
            log_info "Dry Run: Would install: $mod"
            INSTALLED_CONFIGS+=("$mod")
        elif deploy_tree "configs/$mod" "$HOME/.config/$mod"; then
            log_success "Riced out: $mod"
            INSTALLED_CONFIGS+=("$mod")
        else
            log_fail "Failed to install config: $mod"
            FAILED_CONFIGS+=("$mod")
        fi
    done < <(get_deployable_modules)

    for dir in local:.local Pictures:Pictures; do
        local src="${dir%:*}" dest="$HOME/${dir#*:}"
        if [ ! -d "$src" ]; then continue; fi
        if $DRY_RUN; then
            log_info "Dry Run: Would copy $src/ -> $dest/"
        elif deploy_tree "$src" "$dest"; then
            log_success "Copied $src/ -> $dest/"
        else
            log_fail "Failed to copy some files from $src/"
        fi
    done

    setup_mpd
    setup_noctalia
    setup_icons
}

# YAMIS is downloaded, not stored in the repo. Re-running the installer updates it.
readonly YAMIS_REPO="https://github.com/googIyEYES/YAMIS"

download_icons() {
    local icons="$HOME/.local/share/icons" stamp="$LOG_DIR/yamis.commit" tmp latest
    if ! $HAS_INTERNET; then log_warn "Offline. Skipping the icon update."; return 0; fi

    latest=$(git ls-remote "$YAMIS_REPO" HEAD 2>>"$LOG_FILE" | cut -f1) || latest=""
    if [ -z "$latest" ]; then log_warn "Could not check YAMIS. Keeping current icons."; return 0; fi
    if [ -f "$icons/YAMIS/index.theme" ] && [ "$(cat "$stamp" 2>/dev/null)" = "$latest" ]; then
        log_success "YAMIS icons are up to date."
        return 0
    fi

    tmp=$(mktemp -d)
    # Unpack aside first, so a broken download never removes working icons.
    if curl -fsSL --retry 3 -o "$tmp/yamis.tar.gz" "$YAMIS_REPO/raw/$latest/monochrome-icon-theme.tar.gz" 2>>"$LOG_FILE" \
        && tar -xzf "$tmp/yamis.tar.gz" -C "$tmp" 2>>"$LOG_FILE" \
        && [ -f "$tmp/YAMIS/index.theme" ] \
        && mkdir -p "$icons" \
        && rm -rf "$icons/YAMIS" \
        && mv "$tmp/YAMIS" "$icons/YAMIS"; then
        echo "$latest" > "$stamp"
        log_success "YAMIS icons installed/updated."
    else
        log_fail "Could not update YAMIS. See the log."
    fi
    rm -rf "$tmp"
}

# Downloads the icons if needed, then activates them. Never fatal.
setup_icons() {
    local theme="YAMIS"
    local dir="$HOME/.local/share/icons/$theme"
    if $DRY_RUN; then log_info "Dry Run: Would download and set the $theme icons"; return 0; fi
    download_icons

    if [ ! -f "$dir/index.theme" ]; then
        log_warn "$dir/index.theme missing, icon theme not applied."
        FAILED_CONFIGS+=("icon-theme")
        return 0
    fi

    if command -v gtk-update-icon-cache &>/dev/null; then
        gtk-update-icon-cache -qtf "$dir" >>"$LOG_FILE" 2>&1 || true
    fi

    if command -v gsettings &>/dev/null \
        && gsettings set org.gnome.desktop.interface icon-theme "$theme" >>"$LOG_FILE" 2>&1; then
        log_success "Icon theme set to $theme."
    else
        log_warn "Could not set icons. After login run: gsettings set org.gnome.desktop.interface icon-theme $theme"
    fi
}

# MPD needs its data directory (database/log/state/sticker) to exist before it
# starts, and the user service must be enabled or it dies after a reboot.
setup_mpd() {
    if [ ! -d "$HOME/.config/mpd" ] || ! command -v mpd &>/dev/null; then
        return 0
    fi
    if $DRY_RUN; then
        log_info "Dry Run: Would create MPD data dirs and enable mpd.service"
        return 0
    fi

    mkdir -p "$HOME/.local/share/mpd/playlists" "$HOME/.config/mpd/playlists"

    if command -v systemctl &>/dev/null; then
        if systemctl --user enable --now mpd.service >>"$LOG_FILE" 2>&1; then
            systemctl --user restart mpd.service >>"$LOG_FILE" 2>&1 || true
            if systemctl --user is-active --quiet mpd.service; then
                log_success "MPD service enabled and running."
            else
                log_warn "mpd.service enabled but not running. Check: journalctl --user -u mpd"
            fi
        else
            log_warn "Could not enable mpd.service. Run: systemctl --user enable --now mpd"
        fi
    fi
}

# Sprites for poke-pick are downloaded, not stored in the repo. Never fatal.
install_pokemon_gifs() {
    local dir="$HOME/.local/share/poke-gifs"
    local base="https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/versions/generation-v/black-white/animated"

    if ! pacman -Q python-pillow &>/dev/null; then
        install_pkg python-pillow || log_warn "Install python-pillow manually."
    fi
    if ! $HAS_INTERNET; then log_warn "Offline. Skipping Pokemon GIFs."; return 0; fi

    mkdir -p "$dir"
    log_info "Downloading Pokemon GIFs (about 30 MB)..."
    if curl -fsSL --parallel --retry 3 --remove-on-error \
        "$base/[1-649].gif" -o "$dir/#1.gif" 2>>"$LOG_FILE"; then
        log_success "Pokemon GIFs installed."
    else
        log_warn "Some GIFs failed to download. Re-run the installer to retry."
    fi
    rm -f "$HOME/.cache/poke-gif-hues.json"   # make poke-pick rescan
}

set_login_shell() {
    local shell=$1 user
    user=$(id -un)
    if ! grep -qxF "$shell" /etc/shells; then
        echo "$shell" | sudo tee -a /etc/shells >/dev/null || true
    fi
    sudo chsh -s "$shell" "$user" </dev/null >>"$LOG_FILE" 2>&1 \
        || sudo usermod -s "$shell" "$user" >>"$LOG_FILE" 2>&1 || true
    if [ "$(getent passwd "$user" | cut -d: -f7)" = "$shell" ]; then
        log_success "Login shell is now $shell"
    else
        log_fail "Could not change the shell. Run: chsh -s $shell"
        FAILED_PACKAGES+=("shell-change")
    fi
}

phase_install_shell_config() {
    log_step "Terminal Makeover Time"

    local shell_choice
    if $AUTO; then
        # Fish by default. Override: NOCTARA_SHELL=1 (Zsh) or 3 (keep yours)
        shell_choice="${NOCTARA_SHELL:-2}"
    else
        echo -e "  ${BOLD}Pick your shell:${NC}"
        echo -e "  ${GREEN}[1]${NC} Zsh + Powerlevel10k"
        echo -e "  ${GREEN}[2]${NC} Fish + Starship"
        echo -e "  ${YELLOW}[3]${NC} Leave my shell alone"
        echo -e "───────────────────────────────────────────────────────────────────"
        read -rp "Selection [1-3]: " shell_choice
    fi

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
                deploy_file "home/$f" "$HOME/$f"
                log_success "Applied: ~/$f"
            fi
        done

        target_shell=$(command -v zsh 2>/dev/null || echo "/usr/bin/zsh")
        log_info "Changing default shell to Zsh..."
        set_login_shell "$target_shell"

    elif [[ "$shell_choice" == "2" ]]; then
        for dep in fish starship; do
            if ! command -v "$dep" &>/dev/null; then
                install_pkg "$dep" || { log_fail "Could not install $dep"; exit 1; }
            fi
        done

        if [ -d "configs/fish" ]; then
            deploy_tree configs/fish "$HOME/.config/fish"
            log_success "Fish config installed."
        fi
        if [ -f "configs/starship.toml" ]; then
            deploy_file configs/starship.toml "$HOME/.config/starship.toml"
            log_success "Starship config installed."
        fi
        install_pokemon_gifs

        target_shell=$(command -v fish 2>/dev/null || echo "/usr/bin/fish")
        log_info "Changing default shell to Fish..."
        set_login_shell "$target_shell"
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
    local IFS=' '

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
        local f
        for f in ".zshrc" ".p10k.zsh"; do
            if [ -e "$target_dir/$f" ]; then
                cp -a --remove-destination "$target_dir/$f" "$HOME/$f"
                log_success "Restored ~/$f"
            fi
        done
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
    if $interactive; then AUTO=false; else AUTO=true; fi
    if ! $DRY_RUN; then keep_sudo_alive; fi
    phase_validate_env
    phase_system_refresh
    phase_build_noctalia
    phase_inspect_dependencies
    phase_resolve_dependencies
    phase_install_noctara_walls
    phase_install_wallclock
    phase_deploy_configs "$interactive"
    phase_install_shell_config
    phase_signal_environments
    phase_compile_summary

    echo -e "\n${GREEN}═══════════════════════════════════════════════════════════════════${NC}"
    echo -e "${GREEN}${BOLD}                    Finished. Check the summary above.               ${NC}"
    echo -e "${GREEN}          Log out and log back in to see the magic happen.          ${NC}"
    echo -e "${GREEN}                      Enjoy Noctara-Dots 🌿                         ${NC}"
    echo -e "${GREEN}═══════════════════════════════════════════════════════════════════${NC}\n"
}

main() {
    verify_environment
    probe_network
    print_banner

    # Default: full install, no questions. "--menu" shows the other options.
    if [ "${1:-}" != "--menu" ]; then
        DRY_RUN=false
        run_orchestrated_installer false
        return
    fi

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

main "$@"
