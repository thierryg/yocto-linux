# Part V: BSP and boot

This part covers everything between the power button and your application: boot firmware, bootloader, kernel, device tree, and init system. It shows how each piece becomes a recipe or a machine setting, and how to bring up a board with OpenEmbedded without losing days to slow rebuild cycles.

It is written for engineers who own a board support package or integrate one from a vendor. You should know U-Boot, the kernel configuration, and the device tree in general, and have read Part IV, above all [Chapter 19](../part-04-layers-distro-machine-image/19-machine-configuration.md) on machine configuration and [Chapter 21](../part-04-layers-distro-machine-image/21-wic-storage-layout.md) on disk images.

| Chapter | Content |
|---|---|
| [23. Boot chain](23-boot-chain.md) | Firmware stages, U-Boot recipes, boot media, and boot flow standards |
| [24. Linux kernel](24-linux-kernel.md) | Kernel recipes, configuration fragments, external modules, FIT images, and version choice |
| [25. Device tree and board bring-up](25-device-tree-bring-up.md) | Device tree builds, overlays, the bring-up method, and a custom BSP layer |
| [26. Init system and system integration](26-init-system-integration.md) | systemd services, watchdogs, users, and first-boot provisioning |

Two labs go with this part:

- [Lab 10](../../labs/lab-10-kernel-module/README.md): a kernel configuration fragment and an external module, on `qemuarm64`.
- [Lab 11](../../labs/lab-11-bsp-layer/README.md): a BSP layer for a board derived from the Raspberry Pi 4. The build steps work without the board.

Signed boot images build on this part and are covered in [Chapter 36](../part-08-security-compliance/36-verified-boot.md). Boot time is covered in [Chapter 38](../part-09-production-maintenance/38-performance.md).
