#!/usr/bin/env bash

set -e

# Restore terminal state on exit
cleanup() {
    tput cnorm 2>/dev/null || true
    printf "\033[0m"
}
trap cleanup EXIT

#==[Set Directories]
LOG_DIR="/tmp/patchxfcelog"
mkdir -p "$LOG_DIR"

THEME_REPO="https://github.com/Patch-Stitches/patched-xfce"
CLONE_DIR="/tmp/theme-repo"

FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/DepartureMono.zip"
FONT_DIR="$HOME/.local/share/fonts/DepartureMono"
FONT_NAME="DepartureMono Nerd Font"

# Ensure D-Bus session is available for xfconf-query (in case run over SSH/TTY)
if [[ -z "$DBUS_SESSION_BUS_ADDRESS" && -S "/run/user/$(id -u)/bus" ]]; then
    export DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u)/bus"
fi

# ==============================================
# [Formula to set hex values as the print color]
# ==============================================
set_hex() {
    local hex="${1#\#}"

    local r=$((16#${hex:0:2}))
    local g=$((16#${hex:2:2}))
    local b=$((16#${hex:4:2}))

    printf "\033[38;2;%d;%d;%dm" "$r" "$g" "$b"
}

# ========================================================================
# Reusable Box-Drawing Progress Bar Function
# Usage: draw_progress_bar <current> <total> <label> [redraw: 1=yes, 0=no]
# ========================================================================
draw_progress_bar() {
    local current=$1
    local total=$2
    local label=$3
    local redraw=${4:-1}
    local width=40

    local percent=$((current * 100 / total))
    local filled=$((current * width / total))
    local empty=$((width - filled))

    local bar_filled=""
    local bar_empty=""
    for ((i = 0; i < filled; i++)); do bar_filled+="█"; done
    for ((i = 0; i < empty; i++)); do bar_empty+="░"; done

    local border=""
    for ((i = 0; i < width + 2; i++)); do border+="━"; done

    # Prevent line wrapping on the bottom line (box width is 44 chars + 1 space = 45)
    local cols=$(tput cols 2>/dev/null || echo 80)
    local max_label=$((cols - width - 9))
    if [ "$max_label" -gt 3 ] && [ "${#label}" -gt "$max_label" ]; then
        label="${label:0:$((max_label - 3))}..."
    fi

    if [ "$redraw" -eq 1 ]; then
        tput cuu 3
    fi

    printf "  ┏%s┓\033[K\n" "$border"
    printf "  ┃ %s%s ┃ %3d%% (%d/%d)\033[K\n" "$bar_filled" "$bar_empty" "$percent" "$current" "$total"
    printf "  ┗%s┛ %s\033[K\n" "$border" "$label"
}

# Helper to run a function silently and fail cleanly with log output
run_step() {
    local current=$1
    local total=$2
    local label=$3
    local log_file=$4
    local redraw=$5
    shift 5

    draw_progress_bar "$current" "$total" "$label" "$redraw"

    if ! "$@" > "$log_file" 2>&1; then
        tput cnorm 2>/dev/null || true
        printf "\nError: '%s' failed. Check %s for details:\n" "$label" "$log_file"
        tail -n 15 "$log_file"
        exit 1
    fi
}

# =============================
# [Clone Repo for ascii art]
# =============================
ASCII_REPO="https://github.com/Patch-Stitches/Patch-Arch"
ASCII_DIR="$HOME/Downloads/temp"

cleanup() {
  rm -rf "$ASCII_DIR"
  tput cnorm 2>/dev/null || true
  printf "\033[0m"
}
trap cleanup EXIT

# Start with a clean directory and clone silently
rm -rf "$ASCII_DIR"
mkdir -p "$HOME/Downloads"
git clone --quiet --depth 1 "$ASCII_REPO" "$ASCII_DIR" > /dev/null 2>&1

# Helper function to safely display ascii art files from $ASCII_DIR/ascii/
show_ascii() {
  local file_path="$ASCII_DIR/ascii/$1"
  if [ -f "$file_path" ]; then
    echo ""
    cat "$file_path"
    echo ""
  fi
}

# ========================================================================
# 0. Confirmation Prompt (Enter to confirm, Q or Ctrl+C to quit)
# ========================================================================

# Print cancellation box
print_cancel_box() {
  printf "  ┏━━━━━━━━━━━━━━━━━━━━━━┯━━━┓\n"
  printf "  ┃ Instalation Canceled │  ┃\n"
  printf "  ┗━━━━━━━━━━━━━━━━━━━━━━┷━━━┛\n"
}

set_hex "#cf664e"

show_ascii "zombie.txt"

printf "\n"
printf "  ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓\n"
printf "  ┃ █▀█ ▄▀█ ▀█▀ █▀▀ █ █   ▀▄▀ █▀▀ █▀▀ █▀▀ ┃\n"
printf "  ┃ █▀▀ █▀█  █  █▄▄ █▀█   █ █ █▀  █▄▄ ██▄ ┃\n"
printf "  ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛\n"

printf "  ┏━━━━━━━━━━━━━━━━━━┯━━━┓ ┏━━━━━━━━━━━━━━━━━━━━━━┯━━━┓\n"
printf "  ┃ Enter to confirm │ ↵ ┃ ┃ Q / CTRL + C to quit │  ┃\n"
printf "  ┗━━━━━━━━━━━━━━━━━━┷━━━┛ ┗━━━━━━━━━━━━━━━━━━━━━━┷━━━┛\n"

while true; do
  IFS= read -rsn1 key </dev/tty
  if [[ -z "$key" ]]; then
    break
  elif [[ "$key" == "q" || "$key" == "Q" ]]; then
    print_cancel_box
    exit 0
  fi
done


#==[1 / 2. Patched Arch / Deadfish]
curl -fsSL 'https://raw.githubusercontent.com/Patch-Stitches/Patch-Arch/main/pac.sh' -o /tmp/pac.sh && chmod +x /tmp/pac.sh && /tmp/pac.sh

#==[3. Download, Install & Set DepartureMono Nerd Font as Default]
FONT_INSTALL_LOG="$LOG_DIR/font_install.log"

install_and_set_font() {
    set -e
    echo "Downloading and extracting DepartureMono Nerd Font..."
    mkdir -p "$FONT_DIR"
    curl -fsSL "$FONT_URL" -o /tmp/DepartureMono.zip
    unzip -oq /tmp/DepartureMono.zip -d "$FONT_DIR"
    rm -f /tmp/DepartureMono.zip

    echo "Setting $FONT_NAME as default font..."
    mkdir -p "$HOME/.config/fontconfig"

    cat <<EOF > "$HOME/.config/fontconfig/fonts.conf"
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
  <alias binding="strong">
    <family>monospace</family>
    <prefer><family>$FONT_NAME</family></prefer>
  </alias>
  <alias binding="strong">
    <family>sans-serif</family>
    <prefer><family>$FONT_NAME</family></prefer>
  </alias>
  <alias binding="strong">
    <family>serif</family>
    <prefer><family>$FONT_NAME</family></prefer>
  </alias>
</fontconfig>
EOF

    fc-cache -fv

    if command -v gsettings &> /dev/null; then
        gsettings set org.gnome.desktop.interface monospace-font-name "$FONT_NAME 11" || true
        gsettings set org.gnome.desktop.interface font-name "$FONT_NAME 11" || true
    fi

    if command -v xfconf-query &> /dev/null; then
        xfconf-query -c xsettings -p /Gtk/FontName -s "$FONT_NAME 11" --create -t string
        xfconf-query -c xsettings -p /Gtk/MonospaceFontName -s "$FONT_NAME 11" --create -t string
        xfconf-query -c xfwm4 -p /general/title_font -s "$FONT_NAME Bold 11" --create -t string
    fi
}

#==[4, 5 & 6. Clone Theme Repo, Apply Dotfiles/Wallpaper & Cleanup]
THEME_SETUP_LOG="$LOG_DIR/theme_setup.log"

install_xfce_theme() {
    set -e
    echo "Cloning theme repository..."
    rm -rf "$CLONE_DIR"
    git clone --depth=1 "$THEME_REPO" "$CLONE_DIR"

    echo "Copying .themes and .icons to $HOME..."
    for folder in .themes .icons; do
        if [[ -d "$CLONE_DIR/$folder" ]]; then
            echo " -> Installing $folder into $HOME/$folder..."
            mkdir -p "$HOME/$folder"
            cp -rf "$CLONE_DIR/$folder/." "$HOME/$folder/"
        else
            echo " -> Warning: $CLONE_DIR/$folder not found."
        fi
    done

    # Separate icon themes from GTK/XFWM themes inside ~/.themes
    mkdir -p "$HOME/.icons"
    if [[ -d "$HOME/.themes" ]] && command -v xfconf-query &> /dev/null; then
        for dir in "$CLONE_DIR/.themes"/*/; do
            [[ -d "$dir" ]] || continue
            local dir_name
            dir_name=$(basename "$dir")

            if [[ -d "$dir/gtk-2.0" || -d "$dir/gtk-3.0" || -d "$dir/xfwm4" ]]; then
                echo "Applying XFCE theme: $dir_name..."
                xfconf-query -c xsettings -p /Net/ThemeName -s "$dir_name" --create -t string
                xfconf-query -c xfwm4 -p /general/theme -s "$dir_name" --create -t string
            elif [[ -f "$dir/index.theme" ]]; then
                echo "Moving icon theme $dir_name to ~/.icons and applying..."
                rm -rf "$HOME/.icons/$dir_name"
                mv "$HOME/.themes/$dir_name" "$HOME/.icons/"
                xfconf-query -c xsettings -p /Net/IconThemeName -s "$dir_name" --create -t string
            fi
        done
    fi

    # Install & Set XFCE Wallpaper
    local wallpaper_src="$CLONE_DIR/wallpaper.jpg"
    local wallpaper_dest="$HOME/Pictures/wallpaper.jpg"

    if [[ -f "$wallpaper_src" ]]; then
        echo "Installing wallpaper to $wallpaper_dest..."
        mkdir -p "$HOME/Pictures"
        cp -f "$wallpaper_src" "$wallpaper_dest"

        if command -v xfconf-query &> /dev/null; then
            xfconf-query -c xfce4-desktop -p /backdrop/single-workspace-mode -s true -t bool --create
            xfconf-query -c xfce4-desktop -p /backdrop/single-workspace-number -s 0 -t int --create

            local monitors=("monitor0")
            for status_file in /sys/class/drm/card*-*/status; do
                if [[ -f "$status_file" ]] && grep -q "^connected" "$status_file"; then
                    local raw_name xfce_name
                    raw_name=$(basename "$(dirname "$status_file")" | sed -E 's/^card[0-9]+-//')
                    xfce_name=$(echo "$raw_name" | sed -E 's/-(A|D)-/-/')
                    monitors+=("monitor${xfce_name}" "monitor${raw_name}")
                fi
            done

            for mon in "${monitors[@]}"; do
                xfconf-query -c xfce4-desktop -p "/backdrop/screen0/${mon}/workspace0/last-image" --create -t string -s "$wallpaper_dest"
                xfconf-query -c xfce4-desktop -p "/backdrop/screen0/${mon}/workspace0/image-style" --create -t int -s 5
            done

            xfdesktop --quit 2>/dev/null || true
            nohup xfdesktop >/dev/null 2>&1 &
            disown
        fi
    fi
}

#==[7. Cleanup Temporary Files]
CLEANUP_LOG="$LOG_DIR/cleanup.log"

cleanup_temp_files() {
    set -e
    echo "Cleaning up temporary files..."
    rm -rf "$CLONE_DIR" /tmp/DepartureMono.zip
}

# ========================================================================
# Run Post-Install Setup with Unified Progress Bar
# ========================================================================
tput civis 2>/dev/null || true
set_hex "#cf5b4e"

TOTAL_STEPS=3

run_step 0 "$TOTAL_STEPS" "   [XFCE]: Installing DepartureMono font..." "$FONT_INSTALL_LOG" 0 install_and_set_font
run_step 1 "$TOTAL_STEPS" "   [XFCE]: Installing & applying theme..." "$THEME_SETUP_LOG" 1 install_xfce_theme
run_step 2 "$TOTAL_STEPS" "   [XFCE]: Cleaning up temporary files..." "$CLEANUP_LOG" 1 cleanup_temp_files

draw_progress_bar "$TOTAL_STEPS" "$TOTAL_STEPS" " [XFCE]: Desktop setup complete!" 1
tput cnorm 2>/dev/null || true

set_hex "#cf4e4e"
printf "\n"
printf "  ┌─────────────────┐    ┌───────────────────────────────────────┐   ┌───┐\n"
printf "  │ Setup complete! │    │ Enjoy a lively system for dead people │   │  │\n"
printf "  └─────────────────┘    └───────────────────────────────────────┘   └───┘\n"
printf "\n"
