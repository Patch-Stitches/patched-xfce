#!/usr/bin/env bash

set -e

#==[Pacman Packages]
PACKAGES=(
#===[Needed]
    git
    base-devel
    neovim
    fish
    unzip
    curl
    firefox
    fontconfig
#===[Utitilies]
    
)

#==[Set Directories]
THEME_REPO="https://github.com/Patch-Stitches/patched-xfce/"
CLONE_DIR="/tmp/theme-repo"

FISH_REPO="https://github.com/Patch-Stitches/deadfish"
FISH_CLONE_DIR="/tmp/deadfish-repo"

FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/DepartureMono.zip"
FONT_DIR="$HOME/.local/share/fonts/DepartureMono"
FONT_NAME="DepartureMono Nerd Font"

# Ensure D-Bus session is available for xfconf-query (in case run over SSH/TTY)
if [[ -z "$DBUS_SESSION_BUS_ADDRESS" && -S "/run/user/$(id -u)/bus" ]]; then
    export DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u)/bus"
fi

#==[Reusable Progress Bar Helper]
repeat_char() {
    local count=$1
    local char=$2
    (( count <= 0 )) && return
    local str
    printf -v str "%${count}s" ""
    printf "%s" "${str// /$char}"
}

# Usage: run_with_progress "Label text" "log_file" "sleep_interval" command [args...]
run_with_progress() {
    local label="$1"
    local log_file="$2"
    local interval="$3"
    shift 3

    # Run the target command silently in the background
    "$@" > "$log_file" 2>&1 &
    local cmd_pid=$!

    tput civis 2>/dev/null || true

    local bar_width=40
    local label_len=${#label}
    # Dynamically size box width to fit label + bar + percentage + padding
    local box_inner=$(( label_len + bar_width + 11 ))
    local h_line
    local init_space
    h_line=$(repeat_char "$box_inner" "─")
    init_space=$(repeat_char "$bar_width" "░")

    # Draw the complete 3-line box immediately
    printf "  ┌%s┐\n" "$h_line"
    printf "  │ %s: │%s│   0%% │\n" "$label" "$init_space"
    printf "  └%s┘" "$h_line"

    local progress=0
    while kill -0 "$cmd_pid" 2>/dev/null; do
        if (( progress < 95 )); then
            (( progress += 1 ))
        fi

        local filled=$(( progress * bar_width / 100 ))
        local empty=$(( bar_width - filled ))
        local bar
        local space
        bar=$(repeat_char "$filled" "█")
        space=$(repeat_char "$empty" "░")

        printf "\033[1A\r  │ %s: │%s%s│ %3d%% │\033[1B" "$label" "$bar" "$space" "$progress"
        sleep "$interval"
    done

    if wait "$cmd_pid"; then
        local bar
        bar=$(repeat_char "$bar_width" "█")
        printf "\033[1A\r  │ %s: │%s│ 100%% │\033[1B\n\n" "$label" "$bar"
        tput cnorm 2>/dev/null || true
    else
        tput cnorm 2>/dev/null || true
        printf "\n\nError: '%s' failed. Check %s for details:\n" "$label" "$log_file"
        tail -n 15 "$log_file"
        exit 1
    fi
}

# Restore cursor on unexpected exit
trap 'tput cnorm 2>/dev/null || true' EXIT

#==[End] [Reusable Progress Bar Helper] 

#==[1. Update System & Install Packages]
ASCII_ART="$HOME/.config/fish/ascii/face.txt" # Change this to your ASCII art file path
PACMAN_LOG="/tmp/pacman_install.log"

# Prompt for sudo password upfront before clearing the screen
sudo -v

# Keep sudo alive in the background until the script finishes
while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &

clear
if [[ -f "$ASCII_ART" ]]; then
    cat "$ASCII_ART"
    echo ""
fi

run_with_progress "Installing packages" "$PACMAN_LOG" 0.4 \
    sudo pacman -Syu --needed --noconfirm "${PACKAGES[@]}"

##===============================================
##===============================================

#==[2. Clone Deadfish Config & Set Fish as Default Shell]
FISH_SETUP_LOG="/tmp/fish_setup.log"

setup_fish_env() {
    set -e
    echo "Cloning deadfish repository..."
    rm -rf "$FISH_CLONE_DIR"
    git clone --depth=1 "$FISH_REPO" "$FISH_CLONE_DIR"

    echo "Copying .config files to $HOME/.config..."
    mkdir -p "$HOME/.config"
    cp -rf "$FISH_CLONE_DIR/.config/." "$HOME/.config/"
    rm -rf "$FISH_CLONE_DIR"

    local fish_path
    fish_path="$(command -v fish)"
    if [[ -n "$fish_path" && "$SHELL" != "$fish_path" ]]; then
        echo "Setting fish ($fish_path) as default shell for $USER..."
        sudo chsh -s "$fish_path" "$USER"
    fi
}

run_with_progress "Configuring shell  " "$FISH_SETUP_LOG" 0.08 \
    setup_fish_env

##===============================================
##===============================================

#==[3. Download, Install & Set DepartureMono Nerd Font as Default]
FONT_INSTALL_LOG="/tmp/font_install.log"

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

run_with_progress "Installing font    " "$FONT_INSTALL_LOG" 0.08 \
    install_and_set_font

##===============================================
##===============================================

#==[4, 5 & 6. Clone Theme Repo, Apply Dotfiles/Wallpaper & Cleanup]
THEME_SETUP_LOG="/tmp/theme_setup.log"

install_xfce_theme() {
    set -e
    echo "Cloning theme repository..."
    rm -rf "$CLONE_DIR"
    git clone --depth=1 "$THEME_REPO" "$CLONE_DIR"

    echo "Copying folders to $HOME..."
    for item in "$CLONE_DIR"/.*; do
        local base_name
        base_name=$(basename "$item")
        
        if [[ "$base_name" == "." || "$base_name" == ".." || "$base_name" == ".git" ]]; then
            continue
        fi
        
        echo " -> Installing $base_name into $HOME/"
        cp -rf "$item" "$HOME/"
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

#==[6. Copy Theme .config]
THEME_CONFIG_LOG="/tmp/theme_config.log"

copy_theme_config() {
    set -e
    if [[ -d "$CLONE_DIR/.config" ]]; then
        echo "Copying theme .config files to $HOME/.config..."
        mkdir -p "$HOME/.config"
        cp -rf "$CLONE_DIR/.config/." "$HOME/.config/"
    fi
}

run_with_progress "Copying .config    " "$THEME_CONFIG_LOG" 0.08 \
    copy_theme_config

#==[7. Cleanup Temporary Files]
CLEANUP_LOG="/tmp/cleanup.log"

cleanup_temp_files() {
    set -e
    echo "Cleaning up temporary files..."
    rm -rf "$CLONE_DIR" "$FISH_CLONE_DIR" /tmp/DepartureMono.zip
}

run_with_progress "Cleaning up        " "$CLEANUP_LOG" 0.08 \
    cleanup_temp_files

    printf "  ┌─────────────────┐   ┌───────────────────────────────────────┐   ┌───┐\n"
    printf "  │ Setup complete! │   │ Enjoy a lively system for dead people │   │  │\n"
    printf "  └─────────────────┘   └───────────────────────────────────────┘   └───┘\n" 

    printf "\n" 
