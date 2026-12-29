# meta-acme-bsp

BSP layer for the ACME GW4 gateway, a fictional board derived from the Raspberry Pi 4 Model B.

| Machine | SoC | Differences from the Raspberry Pi 4 |
|---|---|---|
| `acme-gw4` | BCM2711 | NXP PCF85063A RTC on I2C 1, status LED on GPIO 17, factory reset button on GPIO 27, no radio, no display |

## Dependencies

- `openembedded-core`, branch `wrynose`
- `meta-raspberrypi`, branch `wrynose`

## Use

```bash
bitbake-layers add-layer /path/to/meta-raspberrypi /path/to/meta-acme-bsp
bitbake-config-build enable-fragment machine/acme-gw4
bitbake core-image-minimal
```

The image is `tmp/deploy/images/acme-gw4/core-image-minimal-acme-gw4.rootfs.wic.zst`. Copy it to an SD card with `bmaptool copy`. The console is on pins 8 (TX) and 10 (RX) of the 40-pin header, at 115200 baud, 3.3 V.

## Maintenance

Maintainer: ACME BSP team, `bsp@example.com` (fictional). Send each patch by mail to this address, with the prefix `[meta-acme-bsp]`. For vulnerabilities, see `SECURITY.md`. The layer is released under the MIT license, except the device tree, which is under GPL-2.0-only.
