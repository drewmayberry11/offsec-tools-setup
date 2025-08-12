#!/usr/bin/env bash
# Multi-source installer for security tools with a single success/skip/fail report.
# APT-first, with minimal fallbacks for: seclists (git), amass (Go), zaproxy (Flatpak).
# Correctly classifies "Installed" vs "Already Present / Skipped".

set -o pipefail
export DEBIAN_FRONTEND=noninteractive

# -----------------------------
# Config
# -----------------------------
PACKAGES=(
    # Core
    gobuster nmap john hydra sqlmap dirb whois hashcat whatweb wireshark cewl traceroute python3-httpx cupp aircrack-ng
    
    # Recon & DNS
    dnsutils netdiscover arp-scan nbtscan
    
    # SMB / Windows / AD
    smbclient smbmap python3-impacket
    
    # High-speed scanners
    masscan zmap
    
    # Web vulns & fuzzing
    nikto wfuzz ffuf wapiti wafw00f
    
    # Traffic capture / MITM
    tcpdump tshark mitmproxy sslscan
    
    # Auth attacks / wordlists
    medusa ncrack crunch seclists
    
    # Wireless extras
    reaver bully hcxdumptool hcxtools macchanger
    
    # Forensics / RE
    binwalk foremost yara apktool
    
    # Utilities
    netcat-traditional socat jq curl wget
    
    # Heavy hitters available via Debian/alt methods
    metasploit-framework bettercap amass zaproxy
)

# Report file
TIMESTAMP="$(date +'%Y%m%d_%H%M%S')"
REPORT="${HOME}/tool_install_report_${TIMESTAMP}.txt"

# sudo if needed
if [[ $EUID -ne 0 ]]; then SUDO="sudo"; else SUDO=""; fi

# -----------------------------
# State
# -----------------------------
INSTALLED=()
FAILED=()
SKIPPED=()

# -----------------------------
# Helpers
# -----------------------------
log() { printf '%s\n' "$*"; }

pkg_is_installed() { dpkg -s "$1" &>/dev/null; }

cmd_exists() { command -v "$1" >/dev/null 2>&1; }

flatpak_installed() { flatpak info "$1" >/dev/null 2>&1; }

# Minimal prerequisites for fallbacks (installed only once)
ensure_tooling_min() {
    $SUDO apt-get install -y git flatpak golang || true
    flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo || true
}

# -----------------------------
# Special installers (for items not reliably in APT)
# Return codes: 0=installed, 2=already present/skipped, 1=failed, 3=not handled here
# -----------------------------
install_special() {
    local name="$1"
    
    case "$name" in
        seclists)
            # If APT package is installed, treat as skipped (handled earlier by dpkg check)
            # If directory clone already exists, skip
            if [[ -d /usr/share/seclists ]]; then
                return 2
            fi
            # Try APT first
            if $SUDO apt-get install -y seclists; then
                return 0
            fi
            # Fallback: git clone
            $SUDO apt-get install -y git || true
            if [[ ! -d /usr/share/seclists ]]; then
                $SUDO git clone --depth 1 https://github.com/danielmiessler/SecLists.git /usr/share/seclists || return 1
            fi
            return 0
        ;;
        
        amass)
            # Already present?
            if cmd_exists amass; then
                return 2
            fi
            # Try APT (works if available/backports configured)
            if $SUDO apt-get install -y amass; then
                return 0
            fi
            # Fallback: Go install
            $SUDO apt-get install -y golang || true
            GOBIN="${GOBIN:-$HOME/go/bin}"
            go install -v github.com/owasp-amass/amass/v4/...@latest || return 1
            $SUDO ln -sf "$GOBIN/amass" /usr/local/bin/amass || true
            cmd_exists amass && return 0 || return 1
        ;;
        
        zaproxy)
            # Already present via APT?
            if pkg_is_installed zaproxy; then
                return 2
            fi
            # Already present via Flatpak?
            if flatpak_installed org.zaproxy.ZAP; then
                return 2
            fi
            # Try APT first
            if $SUDO apt-get install -y zaproxy; then
                return 0
            fi
            # Fallback: Flatpak
            $SUDO apt-get install -y flatpak || true
            flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo || true
            flatpak install -y flathub org.zaproxy.ZAP && return 0
            return 1
        ;;
        
        *)
            return 3
        ;;
    esac
}

# -----------------------------
# Install one package/tool
# Return codes to caller:
#   0 = installed now
#   2 = already present (skipped)
#   1 = failed
# -----------------------------
install_pkg() {
    local pkg="$1"
    
    # If dpkg knows it, skip as "already present"
    if pkg_is_installed "$pkg"; then
        return 2
    fi
    
    # Try special handler if applicable
    install_special "$pkg"
    case $? in
        0) return 0 ;;
        1) return 1 ;;
        2) return 2 ;;
        3) ;;  # not special -> continue to APT
    esac
    
    # Default path: APT
    if $SUDO apt-get install -y "$pkg"; then
        return 0
    else
        return 1
    fi
}

# -----------------------------
# Reporting
# -----------------------------
write_report() {
    {
        echo "Security Tool Install Report - ${TIMESTAMP}"
        echo "Host: $(hostname) | User: $USER"
        echo "----------------------------------------"
        echo
        echo "Installed (${#INSTALLED[@]}):"
        if ((${#INSTALLED[@]})); then
            for p in "${INSTALLED[@]}"; do
                # Version if APT-managed; non-APT installs may show blank
                ver="$(dpkg-query -W -f='${Version}' "$p" 2>/dev/null || true)"
                echo "  - $p ${ver:+(version: $ver)}"
            done
        else
            echo "  - None"
        fi
        echo
        echo "Already Present / Skipped (${#SKIPPED[@]}):"
        if ((${#SKIPPED[@]})); then
            for p in "${SKIPPED[@]}"; do
                ver="$(dpkg-query -W -f='${Version}' "$p" 2>/dev/null || true)"
                echo "  - $p ${ver:+(version: $ver)}"
            done
        else
            echo "  - None"
        fi
        echo
        echo "Failed (${#FAILED[@]}):"
        if ((${#FAILED[@]})); then
            for p in "${FAILED[@]}"; do
                echo "  - $p"
            done
        else
            echo "  - None"
        fi
        echo
    } > "$REPORT"
    log "Summary written to: $REPORT"
}

trap 'write_report' EXIT

# -----------------------------
# Main
# -----------------------------
log "Updating APT package lists..."
$SUDO apt-get update || log "Warning: apt-get update failed; continuing."

log "Ensuring minimal prerequisites for fallbacks (git/flatpak/go)..."
ensure_tooling_min

for pkg in "${PACKAGES[@]}"; do
    log "Installing: $pkg ..."
    if install_pkg "$pkg"; then
        INSTALLED+=("$pkg")
    else
        rc=$?
        case $rc in
            2) SKIPPED+=("$pkg") ;;
            *) FAILED+=("$pkg") ;;
        esac
    fi
done

# Report is written by trap on EXIT
