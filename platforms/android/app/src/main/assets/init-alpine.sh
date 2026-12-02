ALPINE_ROOT=${ALPINE_ROOT:-$PREFIX/alpine}
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/share/bin:/usr/share/sbin:/usr/local/bin:/usr/local/sbin:/system/bin:/system/xbin:$PREFIX/local/bin
export PS1="\[\e[38;5;46m\]\u\[\033[39m\]@localhost \[\033[39m\]\w \[\033[0m\]\\$ "
export HOME=/public
export TERM=xterm-256color

INSTALLING=false
FAILSAFE=false
PREPARE=false

# Parse internal flags
while [ $# -gt 0 ]; do
    case "$1" in
        --installing)
            INSTALLING=true
            shift
            ;;
        --failsafe)
            FAILSAFE=true
            shift
            ;;
        --prepare)
            PREPARE=true
            shift
            ;;
        --)
            shift
            break
            ;;
        *)
            break
            ;;
    esac
done

# If a command was supplied, execute it and exit
# without it Executor will break
if [ "$INSTALLING" != true ] && [ $# -gt 0 ] && [ "${1#--}" = "$1" ]; then
    exec "$@"
fi

# Android bridge names remain Alpine-compatible for existing community plugins.
required_packages="bash tzdata wget curl gcc-libs procps-ng tar gzip"
missing_packages=""

if ! command -v pacman >/dev/null 2>&1; then
    echo "Invalid Arch Linux ARM rootfs: pacman is missing." >&2
    exit 1
fi
if [ ! -f "$ALPINE_ROOT/etc/pacman.conf" ]; then
    echo "Arch Linux ARM pacman.conf is missing." >&2
    exit 1
fi

if [ "$INSTALLING" = true ] || [ "$PREPARE" = true ]; then
    # Android kernels/PRoot commonly do not expose Landlock. pacman 7 enables
    # its Landlock + alpm download sandbox by default, which fails in this
    # environment before it can download or install packages. Disable only
    # pacman's sandbox; package signature verification remains enabled.
    if ! grep -Eq '^[[:space:]]*DisableSandbox([[:space:]]|$)' "$ALPINE_ROOT/etc/pacman.conf"; then
        sed -i '/^[[:space:]]*\[options\][[:space:]]*$/a DisableSandbox' "$ALPINE_ROOT/etc/pacman.conf"
    fi

    # Prefer official Arch Linux ARM mirrors close to mainland China.
    # The GeoIP redirect at mirror.archlinuxarm.org can select an unreachable
    # endpoint for some Chinese mobile networks, so keep several official
    # mirrors in pacman's fallback order.
    mkdir -p /etc/pacman.d
    cat > /etc/pacman.d/mirrorlist <<'MIRRORS'
## Official Arch Linux ARM mirrors (regional-first fallback order)
Server = http://tw2.mirror.archlinuxarm.org/$arch/$repo
Server = http://tw.mirror.archlinuxarm.org/$arch/$repo
Server = http://de.mirror.archlinuxarm.org/$arch/$repo
Server = http://mirror.archlinuxarm.org/$arch/$repo
MIRRORS

    # Mobile connections may be slow or intermittently reset. Disable
    # pacman's low-speed timeout and serialize downloads for reliability.
    if ! grep -Eq '^[[:space:]]*DisableDownloadTimeout([[:space:]]|$)' "$ALPINE_ROOT/etc/pacman.conf"; then
        sed -i '/^[[:space:]]*\[options\][[:space:]]*$/a DisableDownloadTimeout' "$ALPINE_ROOT/etc/pacman.conf"
    fi
    if ! grep -Eq '^[[:space:]]*ParallelDownloads[[:space:]]*=' "$ALPINE_ROOT/etc/pacman.conf"; then
        sed -i '/^[[:space:]]*\[options\][[:space:]]*$/a ParallelDownloads = 1' "$ALPINE_ROOT/etc/pacman.conf"
    fi

    # The generic Arch ARM image expects systemd-resolved. Acode runs the
    # userspace under PRoot without systemd, so provide Android's active DNS.
    if [ -L /etc/resolv.conf ] || [ ! -f /etc/resolv.conf ]; then
        rm -f /etc/resolv.conf
        : > /etc/resolv.conf
        for property in net.dns1 net.dns2 net.dns3 net.dns4; do
            dns_server=$(getprop "$property" 2>/dev/null)
            case "$dns_server" in
                *[!0-9a-fA-F:.]*|"") ;;
                *) echo "nameserver $dns_server" >> /etc/resolv.conf ;;
            esac
        done
        if [ ! -s /etc/resolv.conf ]; then
            printf 'nameserver 1.1.1.1\\nnameserver 8.8.8.8\\n' > /etc/resolv.conf
        fi
    fi

    if [ ! -d "$ALPINE_ROOT/etc/pacman.d/gnupg" ] || [ -z "$(find "$ALPINE_ROOT/etc/pacman.d/gnupg" -type f -print -quit 2>/dev/null)" ]; then
        pacman-key --init
        pacman-key --populate archlinuxarm
    fi
    # Arch Linux does not support partial upgrades. The bundled rootfs may
    # contain packages linked against an older OpenSSL ABI, so synchronize
    # repositories and upgrade the complete system in the same transaction.
    pacman_ok=false
    for attempt in 1 2 3; do
        echo "Synchronizing and upgrading Arch Linux ARM (attempt $attempt/3)..."
        if pacman -Syu --needed --noconfirm $required_packages; then
            pacman_ok=true
            break
        fi
        if [ "$attempt" -lt 3 ]; then
            echo "Package mirror/network request failed; retrying in $((attempt * 5)) seconds..." >&2
            sleep $((attempt * 5))
        fi
    done
    if [ "$pacman_ok" != true ]; then
        echo "Failed to upgrade Arch Linux ARM after 3 attempts. Check network access to the configured official mirrors." >&2
        exit 1
    fi
    for pkg in $required_packages; do
        pacman -Q "$pkg" >/dev/null 2>&1 || missing_packages="$missing_packages $pkg"
    done
    if [ -n "$missing_packages" ]; then
        echo "Failed to install required Arch Linux ARM packages:$missing_packages" >&2
        exit 1
    fi
fi


if [ ! -f /linkerconfig/ld.config.txt ]; then
    mkdir -p /linkerconfig
    touch /linkerconfig/ld.config.txt
fi


if [ "$INSTALLING" = true ]; then
    echo "Configuring timezone..."

    if [ -n "$ANDROID_TZ" ] && [ -f "/usr/share/zoneinfo/$ANDROID_TZ" ]; then
        ln -sf "/usr/share/zoneinfo/$ANDROID_TZ" /etc/localtime
        echo "$ANDROID_TZ" > /etc/timezone
        echo "Timezone set to: $ANDROID_TZ"
    else
        echo "Failed to detect timezone"
    fi

    mkdir -p "$PREFIX/.configured"

    if [ ! -f "$HOME/.bashrc" ]; then
       touch "$HOME/.bashrc" && chmod 644 "$HOME/.bashrc"
    fi

    echo "Installation completed."
    exit 0
fi



    echo "$$" > "$PREFIX/pid"
    chmod +x "$PREFIX/axs"

    if [ ! -e "$ALPINE_ROOT/etc/acode_motd" ]; then
        cat <<EOF > "$ALPINE_ROOT/etc/acode_motd"
Welcome to Arch Linux ARM in Acode!

Working with packages:

 - Search:  pacman -Ss <query>
 - Install: pacman -S <package>
 - Uninstall: pacman -R <package>
 - Upgrade: pacman -Syu

EOF
    fi

    # Keep the legacy apk command available for community plugins and scripts.
    # It translates common Alpine package operations to Arch's pacman.
    if [ ! -x "$ALPINE_ROOT/usr/local/bin/apk" ]; then
        mkdir -p "$ALPINE_ROOT/usr/local/bin"
        cat <<'APK_COMPAT' > "$ALPINE_ROOT/usr/local/bin/apk"
#!/bin/sh
set -eu
action="${1:-}"
[ $# -eq 0 ] || shift
case "$action" in
    add)
        while [ $# -gt 0 ]; do
            case "$1" in
                --no-cache|--update-cache) shift ;;
                --virtual) shift; [ $# -eq 0 ] || shift ;;
                *) break ;;
            esac
        done
        exec pacman -S --needed --noconfirm "$@"
        ;;
    del|remove) exec pacman -Rns --noconfirm "$@" ;;
    update) exec pacman -Sy --noconfirm ;;
    upgrade) exec pacman -Su --noconfirm ;;
    search)
        [ "${1:-}" = "-x" ] && shift
        exec pacman -Ss "$@"
        ;;
    info)
        if [ "${1:-}" = "-e" ]; then
            shift
            for pkg in "$@"; do pacman -Q "$pkg" >/dev/null 2>&1 || exit 1; done
            exit 0
        fi
        if [ "${1:-}" = "-L" ]; then shift; exec pacman -Ql "$@"; fi
        if [ "${1:-}" = "-W" ]; then shift; exec pacman -Qo "$@"; fi
        exec pacman -Q "$@"
        ;;
    policy) exec pacman -Si "$@" ;;
    version) echo "apk compatibility layer (pacman backend)" ;;
    *) echo "apk compatibility: supported actions: add, del, update, upgrade, search, info, policy" >&2; exit 2 ;;
esac
APK_COMPAT
        chmod 755 "$ALPINE_ROOT/usr/local/bin/apk"
    fi

    # Create acode CLI tool
    if [ ! -e "$ALPINE_ROOT/usr/local/bin/acode" ]; then
        mkdir -p "$ALPINE_ROOT/usr/local/bin"
        cat <<'ACODE_CLI' > "$ALPINE_ROOT/usr/local/bin/acode"
#!/bin/bash
# acode - Open files/folders in Acode editor
# Uses OSC escape sequences to communicate with the Acode terminal

usage() {
    echo "Usage: acode [file/folder...]"
    echo ""
    echo "Open files or folders in Acode editor."
    echo ""
    echo "Examples:"
    echo "  acode file.txt      # Open a file"
    echo "  acode .             # Open current folder"
    echo "  acode ~/project     # Open a folder"
    echo "  acode -h, --help    # Show this help"
}

get_abs_path() {
    local path="$1"
    local abs_path=""

    if command -v realpath >/dev/null 2>&1; then
        abs_path=$(realpath -- "$path" 2>/dev/null)
    fi

    if [[ -z "$abs_path" ]]; then
        if [[ -d "$path" ]]; then
            abs_path=$(cd -- "$path" 2>/dev/null && pwd -P)
        elif [[ -e "$path" ]]; then
            local dir_name file_name
            dir_name=$(dirname -- "$path")
            file_name=$(basename -- "$path")
            abs_path="$(cd -- "$dir_name" 2>/dev/null && pwd -P)/$file_name"
        elif [[ "$path" == /* ]]; then
            abs_path="$path"
        else
            abs_path="$PWD/$path"
        fi
    fi

    echo "$abs_path"
}

open_in_acode() {
    local path=$(get_abs_path "$1")
    local type="file"
    [[ -d "$path" ]] && type="folder"

    # Send OSC 7777 escape sequence: \e]7777;cmd;type;path\a
    # The terminal component will intercept and handle this
    printf '\e]7777;open;%s;%s\a' "$type" "$path"
}

if [[ $# -eq 0 ]]; then
    open_in_acode "."
    exit 0
fi

for arg in "$@"; do
    case "$arg" in
        -h|--help)
            usage
            exit 0
            ;;
        *)
            if [[ -e "$arg" ]]; then
                open_in_acode "$arg"
            else
                echo "Error: '$arg' does not exist" >&2
                exit 1
            fi
            ;;
    esac
done
ACODE_CLI
        chmod +x "$ALPINE_ROOT/usr/local/bin/acode"
    fi

    # Create initrc if it doesn't exist
    #initrc runs in bash so we can use bash features
if [ ! -e "$ALPINE_ROOT/initrc" ]; then
    cat <<'EOF' > "$ALPINE_ROOT/initrc"
# Source rc files if they exist

if [ -f "/etc/profile" ]; then
    source "/etc/profile"
fi

# Environment setup
export PATH=$PATH:/bin:/sbin:/usr/bin:/usr/sbin:/usr/share/bin:/usr/share/sbin:/usr/local/bin:/usr/local/sbin

export HOME=/public
export TERM=xterm-256color
SHELL=/bin/bash
export PIP_BREAK_SYSTEM_PACKAGES=1

# Default prompt with fish-style path shortening (~/p/s/components)
# To use custom prompts (Starship, Oh My Posh, etc.), just init them in ~/.bashrc:
#   eval "$(starship init bash)"
_shorten_path() {
    local path="$PWD"

    if [[ "$HOME" != "/" && "$path" == "$HOME" ]]; then
        echo "~"
        return
    elif [[ "$HOME" != "/" && "$path" == "$HOME/"* ]]; then
        path="~${path#$HOME}"
    fi

    [[ "$path" == "~" ]] && echo "~" && return

    local parts result=""
    IFS='/' read -ra parts <<< "$path"
    local len=${#parts[@]}

    for ((i=0; i<len; i++)); do
        [[ -z "${parts[i]}" ]] && continue
        if [[ $i -lt $((len-1)) ]]; then
            result+="${parts[i]:0:1}/"
        else
            result+="${parts[i]}"
        fi
    done

    [[ "$path" == /* ]] && echo "/$result" || echo "$result"
}

PROMPT_COMMAND='_PS1_PATH=$(_shorten_path); _PS1_EXIT=$?'

# Display MOTD if available
if [ -s /etc/acode_motd ]; then
    cat /etc/acode_motd
fi

check_binary_execution() {
    local cmd="$1"
    local cmd_path=""

    # Ignore shell builtins, keywords, etc.
    [[ -z "$cmd" ]] && return

    # If user executed a path directly (./foo, /path/foo)
    if [[ "$cmd" == */* ]]; then
        cmd_path="$(realpath "$cmd" 2>/dev/null)"
    else
        cmd_path="$(command -v "$cmd" 2>/dev/null)"

        # Resolve symlinks/relative paths
        if [[ -n "$cmd_path" ]]; then
            cmd_path="$(realpath "$cmd_path" 2>/dev/null)"
        fi
    fi

    [[ -z "$cmd_path" ]] && return
    [[ ! -f "$cmd_path" ]] && return

    if [[ "$cmd_path" == /storage/* ]] || \
       [[ "$cmd_path" == /sdcard/* ]]; then
        echo -e "\e[1;31m[!] ATTENTION REQUIRED\e[0m

\e[1;31mThe binary is located in:\e[0m
  \e[36m$cmd_path\e[0m

\e[1;31mBinaries cannot be executed reliably from /sdcard or /storage.\e[0m
These locations are backed by Android's external storage layer and do not support normal Linux executable permissions.

Move your project or binary to a directory under:
  \e[1;32m/home/\e[0m

Example:
  \e[1;32mmv myproject ~/myproject\e[0m
  \e[1;32mcd ~/myproject\e[0m

Then run the binary again.
" >&2
    fi
}

_acode_preexec() {
    # Skip commands executed by the trap itself
    [[ "$BASH_COMMAND" == trap* ]] && return

    local cmd="${BASH_COMMAND%% *}"
    check_binary_execution "$cmd"
}

# Only Android storage needs the check; it costs two subshells per command.
if [ -d /sdcard ] || [ -d /storage ]; then
    # Preserve any existing DEBUG trap and append our handler instead of overwriting it.
    # This avoids clobbering user-installed preexec hooks (starship, fzf, bash-preexec, etc.).
    __acode_existing_debug_trap="$(trap -p DEBUG 2>/dev/null)"
    if [[ -n "${__acode_existing_debug_trap}" ]]; then
        __acode_existing_cmd="$(printf "%s" "${__acode_existing_debug_trap}" | sed -E "s/.*'((.*)?)'.*/\1/")"
    else
        __acode_existing_cmd=""
    fi

    # Only add our handler if it's not already present
    if [[ "${__acode_existing_cmd}" != *"_acode_preexec"* ]]; then
        if [[ -n "${__acode_existing_cmd}" ]]; then
            trap "${__acode_existing_cmd}; _acode_preexec" DEBUG
        else
            trap '_acode_preexec' DEBUG
        fi
    fi
    unset __acode_existing_debug_trap __acode_existing_cmd
fi

# Command-not-found handler
command_not_found_handle() {
    cmd="$1"
    pkg=""
    green="\e[1;32m"
    reset="\e[0m"

    echo -e "The program '$cmd' is not installed.\nSearch for it with:\n ${green}pacman -F $cmd${reset}" >&2

    return 127
}

# Replicate behaviour of termux (non standard)
alias clear='reset'

# Source user configs AFTER defaults (so user can override everything)
if [ -f /etc/bash/bashrc ]; then
    source /etc/bash/bashrc
fi

if [ -f "$HOME/.bashrc" ]; then
    source "$HOME/.bashrc"
fi

EOF
fi

# Add PS1 only if not already present
if ! grep -q 'PS1=' "$ALPINE_ROOT/initrc"; then
    # Smart path shortening (fish-style: ~/p/s/components)
    echo 'PS1="\[\033[1;32m\]\u\[\033[0m\]@localhost \[\033[1;34m\]\$_PS1_PATH\[\033[0m\] \[\$([ \$_PS1_EXIT -ne 0 ] && echo \"\033[31m\")\]\$\[\033[0m\] "' >> "$ALPINE_ROOT/initrc"
    # Simple prompt (uncomment below and comment above if you prefer full paths)
    # echo 'PS1="\[\033[1;32m\]\u\[\033[0m\]@localhost \[\033[1;34m\]\w\[\033[0m\] \$ "' >> "$ALPINE_ROOT/initrc"
fi


chmod +x "$ALPINE_ROOT/initrc"

# --prepare only sets up the environment; the caller serves the terminals
if [ "$FAILSAFE" != true ] && [ "$PREPARE" != true ]; then
    #everytime a terminal is started initrc will run
    "$PREFIX/axs" -c "bash --rcfile /initrc -i"
fi
