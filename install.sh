#!/usr/bin/env bash

set -e

#==[Pacman Packages]
PACKAGES=(
    git
    base-devel
    neovim
    fish
    unzip
    curl
    fontconfig
    # Add your pacman packages here
)

#==[Set Directories]
THEME_REPO="https://github.com/Patch-Stitches/patched-xfce/"
CLONE_DIR="/tmp/theme-repo"

FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/DepartureMono.zip"
FONT_DIR="$HOME/.local/share/fonts/DepartureMono"
FONT_NAME="DepartureMono Nerd Font"

# Ensure D-Bus session is available for xfconf-query (in case run over SSH/TTY)
if [[ -z "$DBUS_SESSION_BUS_ADDRESS" && -S "/run/user/$(id -u)/bus" ]]; then
    export DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u)/bus"
fi

#==[1. Update System & Install Packages]
echo "Updating system and installing pacman packages..."
sudo pacman -Syu --needed --noconfirm "${PACKAGES[@]}"

#==[2. Set Fish as Default Shell]
FISH_PATH="$(command -v fish)"
if [[ "$SHELL" != "$FISH_PATH" ]]; then
    echo "Setting fish ($FISH_PATH) as default shell for $USER..."
    sudo chsh -s "$FISH_PATH" "$USER"
fi

#==[2.5. Download & Install DepartureMono Nerd Font]
echo "Installing DepartureMono Nerd Font..."
mkdir -p "$FONT_DIR"
curl -fsSL "$FONT_URL" -o /tmp/DepartureMono.zip
unzip -oq /tmp/DepartureMono.zip -d "$FONT_DIR"
rm -f /tmp/DepartureMono.zip

#==[3. Set as Default Font]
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

#==[4. Clone Repo & Copy Dotfiles] (.themes, .config, etc.) ---
echo "Cloning theme repository..."
rm -rf "$CLONE_DIR"
git clone --depth=1 "$THEME_REPO" "$CLONE_DIR"

# --- 5. Copy Dotfiles (.themes, .config, etc.) ---
echo "Copying folders to $HOME..."
for item in "$CLONE_DIR"/.*; do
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
        dir_name=$(basename "$dir")

        # If folder has GTK or XFWM files, apply as desktop/window theme
        if [[ -d "$dir/gtk-2.0" || -d "$dir/gtk-3.0" || -d "$dir/xfwm4" ]]; then
            echo "Applying XFCE theme: $dir_name..."
            xfconf-query -c xsettings -p /Net/ThemeName -s "$dir_name" --create -t string
            xfconf-query -c xfwm4 -p /general/theme -s "$dir_name" --create -t string
        # Otherwise, if it has an index.theme (or icon subfolders), move to ~/.icons and apply
        elif [[ -f "$dir/index.theme" ]]; then
            echo "Moving icon theme $dir_name to ~/.icons and applying..."
            rm -rf "$HOME/.icons/$dir_name"
            mv "$HOME/.themes/$dir_name" "$HOME/.icons/"
            xfconf-query -c xsettings -p /Net/IconThemeName -s "$dir_name" --create -t string
        fi
    done
fi

# --- 5.5. Install & Set XFCE Wallpaper ---
WALLPAPER_SRC="$CLONE_DIR/wallpaper.jpg"
WALLPAPER_DEST="$HOME/Pictures/wallpaper.jpg"

if [[ -f "$WALLPAPER_SRC" ]]; then
    echo "Installing wallpaper to $WALLPAPER_DEST..."
    mkdir -p "$HOME/Pictures"
    cp -f "$WALLPAPER_SRC" "$WALLPAPER_DEST"

    if command -v xfconf-query &> /dev/null; then
        xfconf-query -c xfce4-desktop -p /backdrop/single-workspace-mode -s true -t bool --create
        xfconf-query -c xfce4-desktop -p /backdrop/single-workspace-number -s 0 -t int --create

        # Detect all connected monitors directly from /sys/class/drm (no xrandr required)
        MONITORS=("monitor0")
        for status_file in /sys/class/drm/card*-*/status; do
            if [[ -f "$status_file" ]] && grep -q "^connected" "$status_file"; then
                # Extracts e.g. "Virtual-1", "HDMI-A-1", "eDP-1" -> strips "-A-" to match XFCE naming ("HDMI-1")
                raw_name=$(basename "$(dirname "$status_file")" | sed -E 's/^card[0-9]+-//')
                xfce_name=$(echo "$raw_name" | sed -E 's/-(A|D)-/-/')
                MONITORS+=("monitor${xfce_name}" "monitor${raw_name}")
            fi
        done

        # Set wallpaper and style (5 = Zoomed) on all detected monitor paths
        for mon in "${MONITORS[@]}"; do
            xfconf-query -c xfce4-desktop -p "/backdrop/screen0/${mon}/workspace0/last-image" --create -t string -s "$WALLPAPER_DEST"
            xfconf-query -c xfce4-desktop -p "/backdrop/screen0/${mon}/workspace0/image-style" --create -t int -s 5
        done

        # Restart xfdesktop so the new wallpaper renders immediately
        xfdesktop --quit 2>/dev/null || true
        nohup xfdesktop >/dev/null 2>&1 &
        disown
    fi
fi

#==[6. Cleanup]
echo "Cleaning up temporary files..."
rm -rf "$CLONE_DIR"

echo "Setup complete! Log out and back in for all theme, shell, and font changes to take effect"
