#!/bin/sh
# Install Fästis, sticky notes for GNOME, on Ubuntu 26.04:
#
#   curl -fsSL https://sandbranch.github.io/fastis/install.sh | sh
#
# What it does, in order:
#   1. checks that this is Ubuntu (or another apt system) on x86_64
#   2. downloads the newest fastis_*_amd64.deb from
#      https://github.com/sandbranch/fastis/releases/latest
#   3. installs it with `sudo apt install`, which asks for your password
#      and fetches the libraries it needs
#   4. turns on the fastis-positions GNOME Shell extension for you, so notes
#      open where you left them (it starts at your next login)
#
# Running it again updates Fästis. To remove it: sudo apt remove fastis
set -eu

repo=sandbranch/fastis
extension=fastis-positions@sandbranch.github.io

say() { printf '%s\n' "$*"; }
fail() { say "Fästis: $*" >&2; exit 1; }

command -v apt-get >/dev/null 2>&1 ||
    fail "this needs apt (Ubuntu or Debian). Elsewhere, build from source: https://github.com/$repo"
[ "$(uname -m)" = x86_64 ] || fail "the .deb is for x86_64 only. Build from source: https://github.com/$repo"
command -v curl >/dev/null 2>&1 || fail "curl was not found."

. /etc/os-release 2>/dev/null || true
if [ "${ID:-}" != ubuntu ] || [ "${VERSION_ID:-}" != 26.04 ]; then
    say "The .deb is built and tested on Ubuntu 26.04; this is ${PRETTY_NAME:-unknown}."
    say "Trying anyway: apt will refuse if a library is missing."
fi

url=$(curl -fsSL "https://api.github.com/repos/$repo/releases/latest" |
    grep -o '"browser_download_url": *"[^"]*_amd64\.deb"' |
    head -1 | sed 's/.*"\(https[^"]*\)"/\1/')
[ -n "$url" ] || fail "could not find the latest release on GitHub."

dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
deb="$dir/${url##*/}"
say "Downloading ${url##*/}"
curl -fsSL -o "$deb" "$url"
# apt reads the file as its own unprivileged user
chmod 755 "$dir" && chmod 644 "$deb"

say "Installing (sudo asks for your password)"
sudo apt-get install -y "$deb"

# gnome-extensions enable only knows extensions the running shell has
# loaded, and a new one is loaded at the next login. Adding it to the
# enabled list is what enable does, and works now.
if command -v gsettings >/dev/null 2>&1 &&
    enabled=$(gsettings get org.gnome.shell enabled-extensions 2>/dev/null); then
    case "$enabled" in
        *"'$extension'"*) ;;
        "@as []"|"[]") gsettings set org.gnome.shell enabled-extensions "['$extension']" ;;
        *) gsettings set org.gnome.shell enabled-extensions "${enabled%]}, '$extension']" ;;
    esac
else
    say "Could not reach GNOME's settings; after logging in again, run:"
    say "  gnome-extensions enable $extension"
fi

say ""
say "Fästis is installed. Start it from the app grid, or run: fastis"
say "Log out and back in once, so notes open where you leave them."
