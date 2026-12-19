#!/bin/sh
# KNOWN ISSUE: this currently fails. Once UTM releases the stick, macOS's
# storage driver claims its SD-card interface (5), and `utmctl usb connect`
# then fails with "could not claim interface 5: LIBUSB_ERROR_ACCESS".
# Reattaching from UTM's USB menu still works. See README.md.
#
# Reattach the D-Link DWM-222 to a UTM VM: detach it, wait, attach again,
# retrying if macOS still holds part of the stick. Run on the Mac.
#
# Usage: ./reattach-dwm222.sh [VM name]   (default: Linux)

VM="${1:-Linux}"
DEV="2001:7E35"
UTMCTL=/Applications/UTM.app/Contents/MacOS/utmctl

if ! "$UTMCTL" usb list 2>/dev/null | grep -qi "$DEV"; then
    echo "The modem ($DEV) isn't plugged into the Mac. Check that it's in modem mode." >&2
    exit 1
fi

echo "Detaching the modem..."
"$UTMCTL" usb disconnect "$DEV" >/dev/null 2>&1   # fine if it wasn't attached
sleep 4

attached=no
for try in 1 2 3; do
    echo "Attaching to VM '$VM' (try $try)..."
    if out=$("$UTMCTL" usb connect "$VM" "$DEV" 2>&1); then
        attached=yes; break
    fi
    case "$out" in
        *"already connected"*) attached=yes; break ;;
    esac
    echo "  failed: $(echo "$out" | tail -1)"
    "$UTMCTL" usb disconnect "$DEV" >/dev/null 2>&1
    sleep 4
done

if [ "$attached" != yes ]; then
    echo "Couldn't attach the modem. Use UTM's USB menu instead." >&2
    exit 1
fi

# Wait for ModemManager in the VM to pick it up (needs qemu-guest-agent).
echo "Waiting for ModemManager in the VM..."
for i in $(seq 1 12); do
    sleep 5
    if "$UTMCTL" exec "$VM" --cmd /usr/bin/mmcli -L 2>/dev/null | grep -q Modem/; then
        echo "Modem is ready in the VM."
        exit 0
    fi
done
echo "Attached, but ModemManager hasn't reported the modem after 60s." >&2
echo "Check in the VM with: mmcli -L" >&2
exit 1
