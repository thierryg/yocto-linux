# meta-acme

Product layer of the fictional Acme gateway, migrated to Yocto Project 6.0 (Wrynose). It is the solution of Lab 18.

| Recipe or file | Purpose |
|---|---|
| `conf/distro/acme.conf` | Distro of the product |
| `acme-status` | Shell script and systemd service, local files |
| `serialcheck` | Serial test tool, built from a Git repository |
| `busybox` append | Removes the telnet and TFTP clients |
| `acme-image` | Image with a `.wks` disk layout |

Dependency: `openembedded-core`, branch `wrynose`.

Maintainer: this course. Send changes as merge requests to the repository of the course.
