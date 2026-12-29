# meta-acme-gateway

Product layer of the ACME gateway, the solution of Lab 19. It adds to `meta-acme` an application, signed A/B updates with RAUC, and acceptance tests.

## Dependencies

- `openembedded-core`, branch `wrynose`
- `meta-acme`, from the solutions of Labs 8 and 9
- `meta-rauc`, branch `wrynose`

## Content

| Path | Purpose |
|---|---|
| `conf/distro/acme-gateway.conf` | Distro: ACME policy plus RAUC and the signing material |
| `files/wic/acme-gateway.wks.in` | Disk layout |
| `recipes-apps/acme-telemetry/` | Application, its service, and the boot health check |
| `recipes-bsp/` | U-Boot environment and slot selection |
| `recipes-core/` | Images, update bundle, and RAUC configuration |
| `lib/oeqa/runtime/cases/acme_gateway.py` | Acceptance tests for `testimage` |

The layer is released under the MIT license, see `COPYING.MIT`.
