# Lab 17. Solution

## Answers

**Question 1.** The image contains only `ca.cert.pem`, the certificate of the CA. The build uses `signing.key.pem` and `signing.cert.pem` for the bundle. The CA key, `ca.key.pem`, only signs new signing certificates: in a company, it stays offline or in an HSM.

**Question 2.** The root file system is read-only, and each update replaces it. RAUC keeps the slot status and the log of the installations there, and both must survive a change of slot.

**Question 3.** The device never saves the lower counter, so it tries the same broken slot for ever. The rollback only works because each attempt is paid in advance.

**Question 4.** The value is 3 again. `lab17-health.service` succeeded, so systemd reached `boot-complete.target`, and `rauc-mark-good.service` ran `rauc status mark-good`. With U-Boot, RAUC then restores the counter to the value of `boot-attempts-primary`.

**Question 5.** RAUC wrote slot B, because A is running. It first made slot B not bootable, then wrote the image, and only at the end put B in front of `BOOT_ORDER` with 3 attempts. A power cut at any moment leaves slot A in first position.

**Question 6.** The signature verification fails with `unable to get local issuer certificate`, because the certificate does not lead to the CA in the keyring of the device. RAUC checks the signature before it touches a slot, so nothing was written.

**Question 7.** Three times. `lab17-health.service` fails, and its `FailureAction=reboot` restarts the device. `boot-complete.target` is never reached, so `rauc-mark-good.service` never runs and the counter goes down to 0. At the fourth boot, U-Boot takes the other slot.

**Question 8.** The network is the most important one: a version without a network can never be updated again. A simple test is a default route plus a DHCP lease, for example `ip route | grep -q '^default'`, repeated during 30 seconds. Do not test an external server, or an outage of this server would roll back the whole fleet. A second gap is a hang before systemd starts: only a hardware watchdog detects it.

## Files

- [`system.conf`](system.conf): the complete slot configuration. Copy it to `meta-lab17/recipes-core/rauc/files/`.
- [`boot.cmd`](boot.cmd): the complete boot script. Copy it to `meta-lab17/recipes-bsp/lab17-bootscript/files/`.

The part that makes the rollback work:

```text
if test ${BOOT_B_LEFT} -gt 0; then
  setexpr BOOT_B_LEFT ${BOOT_B_LEFT} - 1
  ...
fi
...
saveenv
load virtio 0:${boot_part} ${kernel_addr_r} /boot/Image && booti ${kernel_addr_r} - ${fdt_addr}
reset
```

The last `reset` covers a kernel file that is missing or cannot start. It uses the next attempt.

## Limits of this lab

- The boot chain is not verified. In a product, combine this lab with [Lab 16](../../lab-16-signed-fit-verity/README.md): put the FIT image in each slot, and use the `.verity` image in the bundle.
- `boot.scr` and the environment are on a FAT partition without a signature. Use a U-Boot script inside a signed FIT image, or a compiled-in boot command, and limit the variables that U-Boot reads from the environment.
- No hardware watchdog is configured.
