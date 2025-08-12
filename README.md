# Sec Tools Installer (Debian/Ubuntu)

Automates installation of common security tools on Debian/Ubuntu using APT first, with **minimal fallbacks** for items not reliably packaged (`seclists`, `amass`, `zaproxy`).  
The script classifies results into **Installed**, **Already Present / Skipped**, and **Failed**, and writes a timestamped report.

---

## Features
- Installs a curated set of reconnaissance, web, wireless, forensics, and utility tools.
- APT-first approach; continues on errors (does not stop on failure).
- Fallbacks:
  - `seclists`: clones to `/usr/share/seclists` if APT package missing.
  - `amass`: installs via Go if APT package missing.
  - `zaproxy`: installs via Flatpak if APT package missing.
- Generates a summary report in `$HOME/tool_install_report_<timestamp>.txt`.

---

## Supported Platforms
- Debian 12 (Bookworm) and derivatives.
- Ubuntu 22.04+ should also work.

---

## Requirements
- Internet access.
- A sudo-capable user.
- Disk space (several GB if you include large wordlists and multiple tools).

The script installs these minimal prerequisites automatically when needed:
- `git`, `flatpak`, `golang`.

---

## Quick Start

```bash
# 1) Clone
git clone https://github.com/drewmayberry11/offsec-tools-setup.git
cd <your-repo>

# 2) Make executable
chmod +x install_tools.sh

# 3) Run (sudo is optional; the script elevates when needed)
./install_tools.sh
```

After it finishes, check the report path printed at the end, e.g.:
```
Summary written to: /home/<user>/tool_install_report_YYYYMMDD_HHMMSS.txt
```

---

## Tools Installed

**Core + Recon + Web + Wireless + Forensics + Utilities**
```
gobuster nmap john hydra sqlmap dirb whois hashcat whatweb wireshark cewl traceroute python3-httpx cupp aircrack-ng
dnsutils netdiscover arp-scan nbtscan
smbclient smbmap python3-impacket
masscan zmap
nikto wfuzz ffuf wapiti wafw00f
tcpdump tshark mitmproxy sslscan
medusa ncrack crunch seclists
reaver bully hcxdumptool hcxtools macchanger
binwalk foremost yara apktool
netcat-traditional socat jq curl wget
metasploit-framework bettercap amass zaproxy
```

Notes:
- `python3-impacket` provides Impacket tools (e.g., `secretsdump.py`, `psexec.py`).
- `zaproxy` may be installed via Flatpak (`org.zaproxy.ZAP`) if APT is unavailable.
- `amass` may be installed via Go; the binary is symlinked to `/usr/local/bin/amass`.
- `seclists` may be cloned to `/usr/share/seclists` if not packaged.

---

## Usage Details

### Running again
Re-running is safe. Already-installed packages are classified as **Skipped**.

### Launching ZAP (if installed via Flatpak)
```bash
flatpak run org.zaproxy.ZAP
```

### Verifying a tool
```bash
which nmap
nmap --version
```

### Where wordlists go (SecLists)
- If installed from APT: `/usr/share/seclists`
- If installed via git fallback: `/usr/share/seclists` (depth=1 clone)

---

## Customization

### Add or remove tools
Edit the `PACKAGES=( ... )` array in `install_tools.sh`.  
Items without special handlers are installed via APT by default.

### Disable fallbacks
If you want strict APT-only installs, remove `amass`, `zaproxy`, `seclists` or remove their special-case logic in the script.

---

## Troubleshooting

**APT says package not found**  
- Run `sudo apt-get update` and try again.  
- Ensure `main` (and `contrib`, `non-free-firmware` on Debian) are enabled in `/etc/apt/sources.list`.

**Wireshark capture permissions**  
- By default, non-root capture is disabled. To enable:
  ```bash
  sudo usermod -aG wireshark $USER
  sudo dpkg-reconfigure wireshark-common
  # Log out/in for group membership to take effect
  ```

**Flatpak not found**  
- The script installs Flatpak as needed and adds Flathub. If Flatpak commands fail, run:
  ```bash
  sudo apt-get install -y flatpak
  flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
  ```

**Go binary not on PATH (amass)**  
- The script symlinks the built binary to `/usr/local/bin/amass`. If `amass` is not found:
  ```bash
  ls -l /usr/local/bin/amass
  /usr/local/bin/amass -h
  ```

**Report shows an item under Failed**  
- Check logs on screen and try manual install:
  ```bash
  sudo apt-get install -y <package>
  ```
- For `seclists`/`amass`/`zaproxy`, use the fallback commands shown in the script.

---

## Uninstall

APT-managed packages:
```bash
sudo apt-get remove -y <package>
# or to purge config files
sudo apt-get purge -y <package>
```

Fallback artifacts:
```bash
# SecLists (if cloned)
sudo rm -rf /usr/share/seclists

# amass (Go build + symlink)
sudo rm -f /usr/local/bin/amass
# Optional: remove Go workspace if you created one just for this
# rm -rf "$HOME/go"   # be careful: this deletes your entire Go workspace
```

Flatpak app:
```bash
flatpak uninstall -y org.zaproxy.ZAP
```

---

## Security and Legal Notice
This repository is for **authorized security testing and education** on systems you own or have explicit permission to test. You are solely responsible for compliance with all applicable laws and regulations.

---

## Contributing
- Open an issue for new tools or improvements.
- Run ShellCheck locally before submitting PRs:
  ```bash
  docker run --rm -v "$PWD:/mnt" koalaman/shellcheck:stable install_tools.sh
  ```
- Keep additions APT-first; add fallbacks only when necessary and clearly documented.

---

## License
Recommend **MIT** for the installer. Add your preferred license file as `LICENSE`.

---

## File Overview
- `install_tools.sh` — main installer script.
- `README.md` — this documentation.
