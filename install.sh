#!/usr/bin/env bash

set -e

# --- Configuration ---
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

# Replace this with your actual dotfiles/themes repository URL
THEME_REPO="https://github.com/Patch-Stitches/patched-xfce/"
CLONE_DIR="/tmp/theme-repo"

FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/DepartureMono.zip"
FONT_DIR="$HOME/.local/share/fonts/DepartureMono"
FONT_NAME="DepartureMono Nerd Font"

# Ensure D-Bus session is available for xfconf-query (in case run over SSH/TTY)
if [[ -z "$DBUS_SESSION_BUS_ADDRESS" && -S "/run/user/$(id -u)/bus" ]]; then
    export DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u)/bus"
fi

# --- 1. Update System & Install Packages ---
echo "Updating system and installing pacman packages..."
sudo pacman -Syu --needed --noconfirm "${PACKAGES[@]}"

# --- 2. Set Fish as Default Shell ---
FISH_PATH="$(command -v fish)"
if [[ "$SHELL" != "$FISH_PATH" ]]; then
    echo "Setting fish ($FISH_PATH) as default shell for $USER..."
    sudo chsh -s "$FISH_PATH" "$USER"
fi

# --- 2.5. Download & Install DepartureMono Nerd Font ---
echo "Installing DepartureMono Nerd Font..."
mkdir -p "$FONT_DIR"
curl -fsSL "$FONT_URL" -o /tmp/DepartureMono.zip
unzip -oq /tmp/DepartureMono.zip -d "$FONT_DIR"
rm -f /tmp/DepartureMono.zip

# --- 3. Set as Default Font ---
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

# --- 4. Clone Repo & Copy Dotfiles (.themes, .config, etc.) ---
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

# Automatically detect the theme folder inside $CLONE_DIR/.themes and apply it
if [[ -d "$CLONE_DIR/.themes" ]] && command -v xfconf-query &> /dev/null; then
    THEME_DIR=$(find "$CLONE_DIR/.themes" -mindepth 1 -maxdepth 1 -type d | head -n 1)
    if [[ -n "$THEME_DIR" ]]; then
        THEME_NAME=$(basename "$THEME_DIR")
        echo "Applying XFCE theme: $THEME_NAME..."
        xfconf-query -c xsettings -p /Net/ThemeName -s "$THEME_NAME" --create -t string
        xfconf-query -c xfwm4 -p /general/theme -s "$THEME_NAME" --create -t string
    fi
fi

# Automatically detect an icon theme if .icons exists in the repo
if [[ -d "$CLONE_DIR/.icons" ]] && command -v xfconf-query &> /dev/null; then
    ICON_DIR=$(find "$CLONE_DIR/.icons" -mindepth 1 -maxdepth 1 -type d | head -n 1)
    if [[ -n "$ICON_DIR" ]]; then
        ICON_NAME=$(basename "$ICON_DIR")
        echo "Applying XFCE icon theme: $ICON_NAME..."
        xfconf-query -c xsettings -p /Net/IconThemeName -s "$ICON_NAME" --create -t string
    fi
fi

# --- 5.5. Install & Set XFCE Wallpaper ---
WALLPAPER_SRC="$CLONE_DIR/wallpaper.jpg"
WALLPAPER_DEST="$HOME/Pictures/wallpaper.jpg"

if [[ -f "$WALLPAPER_SRC" ]]; then
    echo "Installing wallpaper to $WALLPAPER_DEST..."
    mkdir -p "$HOME/Pictures"
    cp -f "$WALLPAPER_SRC" "$WALLPAPER_DEST"

    if command -v xfconf-query &> /dev/null; then
        # Update all existing monitor/workspace wallpaper properties and set image-style to Zoomed (5)
        PROPS=$(xfconf-query -c xfce4-desktop -l | grep "last-image$" || true)
        if [[ -n "$PROPS" ]]; then
            for prop in $PROPS; do
                xfconf-query -c xfce4-desktop -p "$prop" -s "$WALLPAPER_DEST"
                style_prop="${prop/last-image/image-style}"
                xfconf-query -c xfce4-desktop -p "$style_prop" -s 5 --create -t int
            done
        elif command -v xrandr &> /dev/null; then
            # Fallback for fresh XFCE installs: detect primary monitor and create properties
            MONITOR=$(xrandr --query | grep " connected" | awk '{print $1}' | head -n 1)
            if [[ -n "$MONITOR" ]]; then
                xfconf-query -c xfce4-desktop -p "/backdrop/screen0/monitor${MONITOR}/workspace0/last-image" --create -t string -s "$WALLPAPER_DEST"
                xfconf-query -c xfce4-desktop -p "/backdrop/screen0/monitor${MONITOR}/workspace0/image-style" --create -t int -s 5
            fi
        fi

        # Force xfdesktop to reload so the wallpaper appears immediately
        xfdesktop --reload || true
    fi
fi

# --- 6. Cleanup ---
echo "Cleaning up temporary files..."
rm -rf "$CLONE_DIR"

echo "Setup complete! Log out and back in for all theme, shell, and font changes to take effect"
