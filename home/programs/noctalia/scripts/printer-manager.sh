#!/usr/bin/env bash
# ==============================================================================
# Fuzzel Printer Manager (Driverless IPP Everywhere / USB via CUPS)
# ==============================================================================
set -uo pipefail

PROMPT_MAIN="󰐪 Printers ❯ "
PROMPT_SCAN="󰑓 Select Device ❯ "
PROMPT_ACT="󰒓 Action ❯ "

notify() {
  notify-send -a "Printer Manager" -u "${2:-normal}" "Printer Manager" "$1" 2>/dev/null || true
}

# 1. Pre-flight check: ensure CUPS CLI is available and daemon is active
if ! command -v lpadmin >/dev/null 2>&1 || ! systemctl is-active --quiet cups; then
  notify "CUPS service is not active. Please deploy printing.nix first." "critical"
  exit 1
fi

# 2. Scan and add a new printer (Network mDNS/IPP or USB)
add_printer_flow() {
  notify "Scanning network (mDNS) and USB for printers..." "low"

  # Query CUPS backends for valid printer URIs
  mapfile -t devices < <(lpinfo -v 2>/dev/null | awk '$2 ~ /^(dnssd|ipp|ipps|usb|socket):\/\// {print $2}')

  if [[ ${#devices[@]} -eq 0 ]]; then
    notify "No network or USB printers found." "normal"
    exit 0
  fi

  selected_uri=$(printf '%s\n' "${devices[@]}" | fuzzel --dmenu -p "$PROMPT_SCAN" -w 65)
  [[ -z "${selected_uri:-}" ]] && exit 0

  # Generate a clean default name from the URI and allow user override
  suggested_name=$(echo "$selected_uri" | sed -E 's|^[a-z]+://||; s|/.*||; s/[^a-zA-Z0-9_-]/_/g' | cut -c1-32)
  printer_name=$(printf '%s\n' "$suggested_name" | fuzzel --dmenu -p "Name ❯ " -l 1)
  [[ -z "${printer_name:-}" ]] && exit 0

  # Sanitize name for CUPS compatibility (alphanumeric, hyphen, underscore only)
  printer_name=$(echo "$printer_name" | tr -cd 'a-zA-Z0-9_-')

  # Register printer using driverless IPP Everywhere
  if err=$(lpadmin -p "$printer_name" -E -v "$selected_uri" -m everywhere 2>&1); then
    cupsenable "$printer_name" 2>/dev/null || true
    cupsaccept "$printer_name" 2>/dev/null || true
    notify "Added printer '$printer_name' successfully." "normal"
  else
    notify "Failed to add '$printer_name': $err" "critical"
  fi
}

# 3. Manage an existing printer
manage_printer_flow() {
  local printer="$1"
  local action

  action=$(printf "★  Set as Default\n󰐪  Print Test Page\n󰆴  Remove Printer" | fuzzel --dmenu -p "$printer ❯ " -l 3)
  [[ -z "${action:-}" ]] && exit 0

  case "$action" in
    *"Set as Default"*)
      if lpoptions -d "$printer" 2>/dev/null; then
        notify "Set '$printer' as default printer." "normal"
      else
        notify "Failed to set default printer." "critical"
      fi
      ;;
    *"Print Test Page"*)
      if printf "NixOS CUPS Test Page\nPrinter: %s\nDate: %s\n" "$printer" "$(date)" | lp -d "$printer" 2>/dev/null; then
        notify "Sent test page to '$printer'." "normal"
      else
        notify "Failed to send test page to '$printer'." "critical"
      fi
      ;;
    *"Remove Printer"*)
      if lpadmin -x "$printer" 2>/dev/null; then
        notify "Removed printer '$printer'." "normal"
      else
        notify "Failed to remove '$printer'." "critical"
      fi
      ;;
  esac
}

# 4. Build main menu: list installed printers + Add option
default_printer=$(lpstat -d 2>/dev/null | awk -F': ' '{print $2}')
menu_items=("󰐕  Add New Printer (Scan Network/USB)")

while IFS= read -r p; do
  [[ -z "$p" ]] && continue
  if [[ "$p" == "$default_printer" ]]; then
    menu_items+=("★  $p")
  else
    menu_items+=("󰐪  $p")
  fi
done < <(lpstat -e 2>/dev/null)

choice=$(printf '%s\n' "${menu_items[@]}" | fuzzel --dmenu -p "$PROMPT_MAIN" -w 45)
[[ -z "${choice:-}" ]] && exit 0

if [[ "$choice" == *"Add New Printer"* ]]; then
  add_printer_flow
else
  # Strip icon prefix to extract exact CUPS queue name
  selected_printer=$(echo "$choice" | awk '{print $2}')
  manage_printer_flow "$selected_printer"
fi
