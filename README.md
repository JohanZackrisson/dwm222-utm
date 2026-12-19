# D-Link DWM-222 in a UTM Ubuntu VM

Fixes for using a D-Link DWM-222 LTE USB stick, passed through to an Ubuntu
VM in [UTM](https://mac.getutm.app/) on a Mac, without having to restart
NetworkManager and ModemManager every time.

## The problem

After the stick is attached to the VM, ModemManager finds it but hangs at
`running setup for device ...` and `mmcli -L` reports no modems.

With debug logging (`mmcli -G DEBUG`) the cause shows up: the stick's QMI
control port (`cdc-wdm0`) times out under UTM's USB passthrough:

```
[cdc-wdm0/qmi] QMI port open operation failed: Transaction timed out
couldn't allocate client for service 'wds': ... CID allocation failed in the CTL client: Transaction timed out
```

Restarting ModemManager seems to fix it, but it doesn't fix the QMI port.
After another ~45 seconds of timeouts, ModemManager gives up on QMI and
falls back to the stick's AT serial ports, which work fine.

## The fix

Tell ModemManager to skip the QMI port for this stick, so it uses the AT
ports straight away. In testing, the modem registered on LTE about 7 seconds
after being attached, with no restart.

Inside the VM:

```bash
sudo sh install-dwm222-mm-rule.sh
```

This installs [`77-dwm222-mm.rules`](77-dwm222-mm.rules) into
`/etc/udev/rules.d/` and reloads udev. If the modem is already attached, it
also restarts ModemManager once so the rule takes effect.

To undo it:

```bash
sudo rm /etc/udev/rules.d/77-dwm222-mm.rules
```

Trade-off: data then goes over PPP on the AT ports rather than QMI, which is
usually slower. This is the same mode a ModemManager restart ends up in.

Tested with the stick in modem mode as `2001:7e35`, on an aarch64 Ubuntu VM
running ModemManager 1.25.95. If your stick shows a different product ID in
`lsusb`, change it in the rule.

## Known issue: UTM doesn't reattach the stick cleanly

The stick is a composite USB device: interfaces 0–4 are the modem, and
interface 5 is a built-in SD-card reader. Whenever UTM releases the stick
(for example when the VM reboots), macOS's mass-storage driver claims
interface 5, even with no card inserted. UTM's command-line tool then can't
attach the stick:

```
could not claim interface 5 (configuration 1): LIBUSB_ERROR_ACCESS
```

Reattaching from UTM's USB menu (disconnect, then connect) does work.

[`reattach-dwm222.sh`](reattach-dwm222.sh) is an attempt to automate that
with `utmctl` from the Mac. **It currently fails** because of the above, and
is kept here in case a UTM update or a fix for the card-reader interface
makes it work.

## License

[MIT](LICENSE)
