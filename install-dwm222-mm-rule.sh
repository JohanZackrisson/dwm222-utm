#!/bin/sh
# Installs a udev rule so ModemManager skips the D-Link DWM-222's QMI control
# port, which times out under UTM USB passthrough and stalls modem setup.
# ModemManager then uses the AT ports directly, with no restart needed.
#
# Run inside the Ubuntu VM:  sudo sh install-dwm222-mm-rule.sh
# Undo:                      sudo rm /etc/udev/rules.d/77-dwm222-mm.rules
set -e

if [ "$(id -u)" -ne 0 ]; then
    echo "Run this as root: sudo sh $0" >&2
    exit 1
fi

RULE=/etc/udev/rules.d/77-dwm222-mm.rules

cat > "$RULE" <<'EOF'
# D-Link DWM-222: the QMI control port times out under UTM USB passthrough,
# which stalls ModemManager setup. Skip it so MM uses the AT ports directly.
ACTION=="add|change", SUBSYSTEM=="usbmisc", KERNEL=="cdc-wdm*", ATTRS{idVendor}=="2001", ATTRS{idProduct}=="7e35", ENV{ID_MM_PORT_IGNORE}="1"
EOF

udevadm control --reload
echo "Installed $RULE"

# If the modem is already attached, apply the rule now.
if [ -e /dev/cdc-wdm0 ]; then
    udevadm trigger --action=change --subsystem-match=usbmisc
    systemctl restart ModemManager
    echo "Modem is attached: re-applied the rule and restarted ModemManager."
fi
