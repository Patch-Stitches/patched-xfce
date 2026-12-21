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
THEME_REPO="https://github.com/Patch-Stitches/patched-xfce/new/main"
CLONE_DIR="~Downloads/tmp/theme-repo"

FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/DepartureMono.zip"
FONT_DIR="$HOME/.local/share/fonts/DepartureMono"
FONT_NAME="DepartureMono Nerd Font"

# --- 1. Update System & Install Packages ---
echo "Updating system and installing pacman packages..."
sudo pacman -Syu --needed --noconfirm "${PACKAGES[@]}"

# --- 2. Set Fish as Default Shell ---
FISH_PATH="$(command -v fish)"
if [[ "$SHELL" != "$FISH_PATH" ]]; then
    echo "Setting fish ($FISH_PATH) as default shell for $USER..."
    sudo chsh -s "$FISH_PATH" "$USER"
fi

# --- 2. Download & Install DepartureMono Nerd Font ---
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

# --- 4. Clone Repo & Copy Dotfiles (.themes, .config, etc.) ---
echo "Cloning theme repository..."
rm -rf "$CLONE_DIR"
git clone --depth=1 "$THEME_REPO" "$CLONE_DIR"

# --- 5.5. Install & Set Wallpaper ---
WALLPAPER_SRC="$CLONE_DIR/wallpaper.png"
WALLPAPER_DEST="$HOME/Pictures/wallpaper.png"

if [[ -f "$WALLPAPER_SRC" ]]; then
    echo "Installing wallpaper to $WALLPAPER_DEST..."
    mkdir -p "$HOME/Pictures"
    cp -f "$WALLPAPER_SRC" "$WALLPAPER_DEST"

    # GNOME / Budgie / Unity
    if command -v gsettings &> /dev/null && [[ "$XDG_CURRENT_DESKTOP" == *"GNOME"* ]]; then
        gsettings set org.gnome.desktop.background picture-uri "file://$WALLPAPER_DEST"
        gsettings set org.gnome.desktop.background picture-uri-dark "file://$WALLPAPER_DEST"
    # Cinnamon
    elif command -v gsettings &> /dev/null && [[ "$XDG_CURRENT_DESKTOP" == *"Cinnamon"* ]]; then
        gsettings set org.cinnamon.desktop.background picture-uri "file://$WALLPAPER_DEST"
    # KDE Plasma 5 & 6
    elif command -v plasma-apply-wallpaperimage &> /dev/null; then
        plasma-apply-wallpaperimage "$WALLPAPER_DEST"
    # XFCE
    elif command -v xfconf-query &> /dev/null && [[ "$XDG_CURRENT_DESKTOP" == *"XFCE"* ]]; then
        xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitor0/workspace0/last-image -s "$WALLPAPER_DEST" || true
    # Window Managers (i3, bspwm, dwm, Openbox) using feh
    elif command -v feh &> /dev/null; then
        feh --bg-fill "$WALLPAPER_DEST" || true
    fi
fi

echo "Copying folders to $HOME..."
# Loop through hidden folders in the repo (like .themes, .config, .icons)
for item in "$CLONE_DIR"/.*; do
    base_name=$(basename "$item")
    
    # Skip '.' (current dir), '..' (parent dir), and '.git' metadata
    if [[ "$base_name" == "." || "$base_name" == ".." || "$base_name" == ".git" ]]; then
        continue
    fi
    
    echo " -> Installing $base_name into $HOME/"
    cp -rf "$item" "$HOME/"
done

# --- 5. Cleanup ---
#echo "Cleaning up temporary files..."
#rm -rf "$CLONE_DIR"

echo "Setup complete! Log out and back in for all theme and font changes to take effect."
