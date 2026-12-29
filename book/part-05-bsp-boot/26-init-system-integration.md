# Chapter 26. Init system and system integration

A product is more than installed packages. Services must start in the right order, restart after a failure, run without root privileges, and find their data after an update. This chapter shows how to express these properties in recipes and in the distro, instead of fixing them on the target.

## Objectives

After this chapter, you can:

- Select an init system and list what the choice changes.
- Package a systemd service with a watchdog, a user, and the right startup policy.
- Name devices, configure the network, and wait for a valid clock.
- Keep user and group IDs stable between releases.
- Separate the generic image from the identity of each device.

## 26.1 systemd, SysVinit, and BusyBox init: selection and consequences

The init system is a distro decision. One variable selects a consistent set of defaults:

| `INIT_MANAGER` | Init | Device manager | Added to `DISTRO_FEATURES` | Fits |
|---|---|---|---|---|
| `systemd` | systemd | systemd-udevd | `systemd usrmerge` | Most products with a few services |
| `sysvinit` | SysVinit | udev | `sysvinit` | Existing products with init scripts |
| `mdev-busybox` | BusyBox init | BusyBox mdev | Nothing | Very small images |

```bitbake
# conf/distro/acme.conf
INIT_MANAGER = "systemd"
```

In release 6.0, the default without a distro (`nodistro`) is `systemd`. Poky still sets `sysvinit`. Set the variable explicitly in your distro, so that a change of default in the project does not change your product.

> **Legacy LTS (5.0):** In Scarthgap, the default is `none`, which leaves older defaults in place. The value `none` no longer exists in 6.0. A build that relied on it changes its init system during the migration.

The selection is a set of `VIRTUAL-RUNTIME_*` variables, among them `VIRTUAL-RUNTIME_init_manager`, `VIRTUAL-RUNTIME_dev_manager`, and `VIRTUAL-RUNTIME_login_manager`. The package group `packagegroup-core-boot` installs their values. The consequences go further:

- Recipes that inherit `systemd` install unit files only if the distro feature is present. Recipes that inherit `update-rc.d` do the same for init scripts with the feature `sysvinit`.
- systemd requires the merged `/usr` layout. A recipe that installs to a hard-coded `/lib` fails its packaging checks. Use `${nonarch_base_libdir}` or `${systemd_system_unitdir}`.
- Changing the init system rebuilds many recipes, because the feature is part of their signatures.
- systemd brings a journal, a network manager, time synchronization, a watchdog manager, and sandboxing. With the other two, each function is a separate choice and a separate package.

Choose SysVinit or BusyBox init for a reason that you can write down, such as a storage limit or an existing set of certified scripts. "It is simpler" rarely survives the first requirement for supervision.

## 26.2 Services, sockets, watchdogs, and presets in recipes

This service reports when it is ready, answers a watchdog, and runs as its own user:

```ini
# files/acme-agent.service.in
[Unit]
Description=ACME gateway agent
Wants=network-online.target
After=network-online.target
StartLimitIntervalSec=300
StartLimitBurst=5
StartLimitAction=reboot

[Service]
Type=notify
ExecStart=@BINDIR@/acme-agent
User=acme
StateDirectory=acme-agent
WatchdogSec=30
Restart=on-failure
RestartSec=2

[Install]
WantedBy=multi-user.target
```

```c
/* files/acme-agent.c, main loop without error handling */
#include <systemd/sd-daemon.h>
#include <unistd.h>

static int self_check(void)
{
	/* Test real work here: last message sent, queue length, ... */
	return 1;
}

int main(void)
{
	uint64_t usec = 0;

	sd_watchdog_enabled(0, &usec);  /* WatchdogSec=, in microseconds */
	sd_notify(0, "READY=1");
	for (;;) {
		if (self_check())
			sd_notify(0, "WATCHDOG=1");
		usleep(usec ? usec / 2 : 1000000);
	}
}
```

```bitbake
# recipes-acme/acme-agent/acme-agent_1.0.bb
SUMMARY = "Agent of the ACME gateways"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

DEPENDS = "systemd"
SRC_URI = "file://acme-agent.c file://acme-agent.service.in file://agent.conf"
S = "${UNPACKDIR}"

inherit pkgconfig systemd useradd features_check
REQUIRED_DISTRO_FEATURES = "systemd"

SYSTEMD_SERVICE:${PN} = "acme-agent.service"

USERADD_PACKAGES = "${PN}"
USERADD_PARAM:${PN} = "--system --no-create-home --home-dir ${localstatedir}/lib/acme-agent \
                       --shell /sbin/nologin --user-group acme"

do_compile() {
    ${CC} ${CFLAGS} ${LDFLAGS} acme-agent.c -o acme-agent $(pkg-config --cflags --libs libsystemd)
    sed -e 's,@BINDIR@,${bindir},' acme-agent.service.in > acme-agent.service
}

do_install() {
    install -Dm 0755 acme-agent ${D}${bindir}/acme-agent
    install -Dm 0644 acme-agent.service ${D}${systemd_system_unitdir}/acme-agent.service
    # The file can hold a token: readable by the service, not by everyone
    install -Dm 0640 agent.conf ${D}${sysconfdir}/acme/agent.conf
    chown root:acme ${D}${sysconfdir}/acme/agent.conf
}
```

**Enable or not.** `SYSTEMD_AUTO_ENABLE:${PN}` is `enable` by default. The class writes this choice twice: a post-install script enables the unit while the image is built, and a preset file, `98-<package>.preset`, records the same policy for the target. The systemd recipe adds `99-default.preset` with the line `disable *`, so a unit that no preset names stays disabled.

To ship a service without starting it, set the value to `disable` in an append file:

```bitbake
SYSTEMD_AUTO_ENABLE:${PN} = "disable"
```

A preset file of your distro with a lower number, such as `90-acme.preset`, has priority over the generated one **on the target**. It cannot disable a unit in the image: the image class applies presets with `--preset-mode=enable-only`, after the post-install scripts have already enabled the unit.

**Socket activation.** Name the socket unit in `SYSTEMD_SERVICE:${PN}` instead of the service. The class finds the service with the same base name and packages it too. The program then starts at the first connection, which shortens the boot, and no connection is lost during a restart.

**Three levels of supervision.** Each level covers the failure of the one below:

| Level | Detects | Setting |
|---|---|---|
| Service watchdog | A blocked process | `WatchdogSec=` in the unit, `WATCHDOG=1` messages in the program |
| Restart limit | A service that fails again and again | `StartLimitBurst=` with `StartLimitAction=` |
| Hardware watchdog | A blocked kernel or systemd | `WATCHDOG_RUNTIME_SEC` in the systemd recipe |

```bitbake
# recipes-core/systemd/systemd_%.bbappend in the distro layer
WATCHDOG_RUNTIME_SEC = "20s"
```

This variable sets `RuntimeWatchdogSec=` in `system.conf`: systemd then opens `/dev/watchdog0` and feeds it. Do not run a second watchdog daemon on the same device.

> **Warning:** `StartLimitAction=reboot` on a service that can never start creates a reboot loop. Combine it with a boot counter in the bootloader that selects the previous slot, as shown in [Chapter 37](../part-08-security-compliance/37-ota-updates.md).

```mermaid
sequenceDiagram
    participant K as Kernel
    participant S as systemd, PID 1
    participant D as udevd and networkd
    participant A as acme-agent
    participant W as Hardware watchdog
    K->>S: Execute /sbin/init
    S->>W: Open and set the timeout
    S->>S: Read units and presets,<br/>mount filesystems
    S->>D: sysinit.target: start
    D->>D: Create device links,<br/>load modules
    D-->>S: network-online.target reached
    S->>A: Start as user acme
    A->>A: Read the configuration,<br/>open devices
    A-->>S: READY=1
    Note over S: multi-user.target reached
    loop Every 15 s
        A-->>S: WATCHDOG=1
    end
    loop Every 10 s
        S->>W: Feed
    end
    Note over A: Process blocks
    S->>A: No message for 30 s: abort and restart
```

*Figure D26.1. systemd startup of a product application, with both watchdogs.*

## 26.3 udev rules, networking, and time synchronization

**Device names.** The kernel numbers devices in the order of detection. `/dev/ttyUSB0` can be another device after the next boot. A rule gives a stable name and the right group:

```text
# files/60-acme-modem.rules
SUBSYSTEM=="tty", ATTRS{idVendor}=="1e0e", ATTRS{idProduct}=="9001", ENV{ID_USB_INTERFACE_NUM}=="02", SYMLINK+="modem-at", GROUP="dialout", MODE="0660", TAG+="systemd"
```

```bitbake
do_install:append() {
    install -Dm 0644 ${UNPACKDIR}/60-acme-modem.rules \
        ${D}${nonarch_base_libdir}/udev/rules.d/60-acme-modem.rules
}
FILES:${PN} += "${nonarch_base_libdir}/udev/rules.d"
```

With `TAG+="systemd"`, a service can wait for the device with `BindsTo=dev-modem\x2dat.device` and `After=` on the same unit. Do not start long programs from a rule with `RUN+=`: udev stops them.

**Networking.** With systemd, `systemd-networkd` and `systemd-resolved` are enabled by default. The recipe `systemd-conf` installs `80-wired.network`, which starts DHCP on all Ethernet interfaces. A product with its own policy removes this file and adds its own:

```bitbake
# recipes-core/systemd/systemd-conf_%.bbappend
PACKAGECONFIG:remove = "dhcp-ethernet"
FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
SRC_URI += "file://20-uplink.network"

do_install:append() {
    install -Dm 0644 ${UNPACKDIR}/20-uplink.network \
        ${D}${systemd_unitdir}/network/20-uplink.network
}
```

Choose **one** manager for each interface. For Wi-Fi and modems with changing connections, NetworkManager from `meta-openembedded` is often a better fit. Then remove `networkd` from the `PACKAGECONFIG` of systemd.

`network-online.target` waits until an interface has an address. If a cable can be absent, the wait delays every service that depends on this target. An application that handles a missing network itself starts faster and is more robust.

**Time.** Many boards have no battery-backed clock. TLS then fails, because certificates seem not yet valid. systemd first moves the clock forward to a build date, or to the time that `systemd-timesyncd` saved before the last shutdown. `systemd-timesyncd` then synchronizes over SNTP.

- Set your own servers with a drop-in file in `timesyncd.conf.d/`. A product must not depend on the default servers of a project.
- A service that needs a correct clock uses `After=time-sync.target`, and the image must enable `systemd-time-wait-sync.service`. Without the latter, the target does not wait for a real synchronization.
- If the board has an RTC, build its driver and its bus driver into the kernel, and set the machine feature `rtc`.

## 26.4 Users, groups, file ownership, and static IDs

`useradd` creates accounts when the package is installed: in the build sysroot, so that `chown` works in `do_install`, and in the root filesystem. `do_install` runs under `pseudo`, which records owners without root rights on the host.

| Variable | Content |
|---|---|
| `USERADD_PACKAGES` | Packages that carry the commands |
| `USERADD_PARAM:<package>` | Arguments of `useradd`, one user per entry, separated by `;` |
| `GROUPADD_PARAM:<package>` | Arguments of `groupadd` |
| `GROUPMEMS_PARAM:<package>` | Arguments of `groupmems`, to add an existing user to a group |

By default, `useradd` takes the next free number. The number depends on the installation order, so it can **change between two releases**. Files on a data partition keep the old number, and after an update they belong to another service. Static IDs prevent this:

```bitbake
# conf/distro/acme.conf
USERADDEXTENSION = "useradd-staticids"
USERADD_UID_TABLES = "files/acme-passwd"
USERADD_GID_TABLES = "files/acme-group"
USERADD_ERROR_DYNAMIC = "error"
```

```text
# files/acme-passwd in the distro layer, with the format of /etc/passwd
acme::850:850::/var/lib/acme-agent:/sbin/nologin

# files/acme-group
acme::850:
```

BitBake searches the tables along `BBPATH`. With `USERADD_ERROR_DYNAMIC = "error"`, a recipe that creates an account missing from the tables is an error. Use `warn` for the first build, collect the list, then switch. Do this **before** the first product release: a later change of numbers needs a migration of the data partition.

> **Warning:** Never set a password in `USERADD_PARAM` for a product. All devices would share it, and the hash is in the image. [Chapter 35](../part-08-security-compliance/35-system-hardening.md) covers credentials.

The QA check `host-user-contaminated` warns when a file belongs to the user who runs the build. The usual cause is `cp -a` or `tar` in `do_install`. Use `install`, or `cp -R --no-dereference --preserve=mode,links`.

## 26.5 Factory data and first-boot provisioning

An image is identical for all devices. A device has an identity: serial number, MAC addresses, keys, certificates, calibration. Keep the two apart:

| Data | Where | Written by | Survives an update |
|---|---|---|---|
| Identity: serial number, device key | Secure element, OTP, or a read-only factory partition | Factory tool | Yes, never rewritten |
| Configuration: network, customer settings | Data partition | Application | Yes |
| State: databases, logs | Data partition | Application | Yes, with a migration |
| Defaults | Root filesystem | Build | Replaced |

**Work at first boot** should be small. Each step can be interrupted by a power loss, so it must be safe to run twice. A provisioning service creates the missing items on the data partition:

```ini
# files/acme-provision.service
[Unit]
Description=First-boot provisioning
RequiresMountsFor=/data
ConditionPathExists=!/data/.provisioned
Before=acme-agent.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/libexec/acme-provision
ExecStartPost=/usr/bin/touch /data/.provisioned

[Install]
WantedBy=multi-user.target
```

The program writes each file under a temporary name, calls `fsync`, and renames it. The marker comes last.

Why not `ConditionFirstBoot=yes`? systemd decides from `/etc/machine-id`. A missing file or the text `uninitialized` means a first boot. OpenEmbedded creates an **empty** file in the image, which means that it is not a first boot, so the condition is never true. The image feature `stateless-rootfs` changes this behavior.

The empty file has another effect. On a writable root filesystem, systemd generates an ID and saves it. On a read-only one, it uses a temporary ID that differs at each boot, and the journal starts a new directory each time. Pass a stable value with `systemd.machine_id=` on the kernel command line, or make `/etc` writable with the image feature `overlayfs-etc` ([Chapter 20](../part-04-layers-distro-machine-image/20-images-rootfs.md)).

**Post-install scripts on the target.** `pkg_postinst_ontarget:${PN}` postpones a script to the first boot, when it cannot run on the build host. It needs a writable root filesystem. With the image feature `read-only-rootfs`, the image build fails if such a script remains, and names the packages. Treat this error as useful: do the work at build time, or in a provisioning service.

**Secrets.** Generate keys on the device when you can. A private key that never leaves the device does not need a secure factory network. SSH host keys follow the same rule: do not ship them in the image.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| The service is installed but does not start | `SYSTEMD_AUTO_ENABLE` is `disable`, or there is no `[Install]` section | `systemctl is-enabled`, then check the recipe |
| `Didn't find service unit '...', specified in SYSTEMD_SERVICE` | The unit is not installed in `${systemd_system_unitdir}` | Fix `do_install` |
| The unit file is in no package, or missing | The distro feature `systemd` is not set | Set `INIT_MANAGER`, and use `REQUIRED_DISTRO_FEATURES` |
| A `Type=notify` service times out at startup | The program never sends `READY=1` | Add the call, or use another type |
| Boot is delayed by about two minutes | `systemd-networkd-wait-online` waits for a cable that is absent | Remove the dependency on `network-online.target` |
| Files on the data partition have the wrong owner after an update | Dynamic UIDs changed | Static IDs, and one migration step |
| Every device has the same SSH host key | Keys generated at build time | Generate them on the device |

## Summary

- `INIT_MANAGER` selects a set of components. State it in your distro.
- The class `systemd` packages units and records the enable policy, at build time and as a preset.
- Supervision has three levels: service, restart limit, and hardware.
- Static IDs are cheap before the first release and expensive after it.
- The image is generic, the identity is on a separate partition, and first-boot work can run twice.

The labs of this part exercise the machine and kernel side of these topics: [Lab 10](../../labs/lab-10-kernel-module/README.md) builds the software watchdog, and [Lab 11](../../labs/lab-11-bsp-layer/README.md) adds the RTC and the data partition.

## Review questions

1. A build on Scarthgap without a distro used `INIT_MANAGER = "none"`. What happens with 6.0, and what do you write in your distro?
2. A preset file with `disable acme-agent.service` in your distro layer has no effect in the image. Why, and what do you use instead?
3. Which failure does each of the three watchdog levels detect?
4. After an update, a database on the data partition is owned by the wrong user. Explain the mechanism and the prevention.
5. Why is `ConditionFirstBoot=yes` never true on a default OpenEmbedded image?
