# Part X: Capstone project

One product, from its requirements to its first release

## Agenda

- Requirements and architecture
- Layers, distro, and machine
- Application, service, and SDK
- Storage, updates, and rollback
- CI, tests, and evidence
- Release checklist and design review
- Lab 19: two days, teams of two or three

> **Trainer:** Nothing in this part is new. If a team is lost, send them back to the chapter, not to the solution.

## Requirements come first

| Requirement | Consequence |
|---|---|
| Ten years in the field | LTS, planned migrations, archived sources |
| No technician on site | A/B slots, automatic rollback |
| Power can fail | Read-only root, atomic writes |
| Sold in the EU | SBOM, CVE handling, signed updates |
| Two board suppliers | Machine separate from distro and image |

## Product architecture

{{diagram D41.1}}

## Four layers, four owners

| Layer | Owner | Changes when |
|---|---|---|
| `openembedded-core`, `meta-rauc` | Upstream | Point release |
| BSP layer | Hardware team | Board changes |
| `meta-acme` | Platform team | Policy changes |
| `meta-acme-gateway` | Product team | Product changes |

Test: can you add a second board without a change in the product layer?

## A derived distro

```bitbake
require conf/distro/acme.conf

DISTRO = "acme-gateway"
DISTROOVERRIDES = "acme:acme-gateway"
DISTRO_FEATURES:append = " rauc"
```

> **Warning:** Without `DISTROOVERRIDES`, every `:acme` append is ignored, and nothing tells you.

## The application contract

- Its own user, one writable directory
- `rename()` for atomic records
- `Type=notify`: ready means ready
- Watchdog ping **after** useful work
- Sandboxed by systemd

> **Trainer:** Ask what a watchdog that is pinged by a timer thread proves. Answer: that the timer thread runs.

## Who decides to keep an update?

| Program | Role |
|---|---|
| U-Boot | Counts: decrements before the kernel starts |
| Health check | Judges: does the product work? |
| RAUC | Confirms: resets the counter |

Remove one, and a class of failures is no longer covered.

## Same bits in the factory and in the field

- The factory writes a disk image, the field writes a bundle
- `wic` edits `fstab` when the layout declares mount points
- The bundle does not get that change
- Result: `/data` disappears after the first update

Fix: write `fstab` in the image recipe, and copy the ext4 file with `rawcopy`.

## Release process

{{diagram D41.2}}

> **Trainer:** Insist on the update from the version in the field. Most teams only test a fresh installation.

## A release is evidence

- Disk image, block map, and update bundle
- Package manifest and SPDX document
- CVE report with decisions
- Layer revisions, configuration, and source archives
- Test report

## Questions for the design review

- Which requirement has no test?
- Was a rollback shown, from each version in the field?
- Who can sign, and what if the key leaks?
- Is each ignored CVE still justified?
- How much of a slot is free?
- When does LTS support end, and who pays for the migration?

## Lab 19: industrial gateway

- Nine requirements, no commands
- Design first, then distro, application, images, and bundle
- Demonstrate an update and a rollback
- Run `release-check.sh`, then `verify.sh`
- Present to another team in 15 minutes

## Recap

- Requirements justify each part
- Layers follow owners
- Counter, judgment, confirmation: three parts of a rollback
- Factory image and bundle contain the same bits
- Ship the evidence with the binary
