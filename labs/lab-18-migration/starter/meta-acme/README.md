# meta-acme

Product layer of the fictional Acme gateway, written for Yocto Project 5.0 (Scarthgap). It is the starting point of Lab 18.

| Recipe or file | Purpose |
|---|---|
| `conf/distro/acme.conf` | Distro of the product |
| `acme-status` | Shell script and systemd service, local files |
| `serialcheck` | Serial test tool, built from a Git repository |
| `busybox` append | Removes the telnet and TFTP clients |
| `acme-image` | Image with a `.wks` disk layout |

Dependency: `openembedded-core`, branch `scarthgap`.

Maintainer: this course. Send changes as merge requests to the repository of the course.
