# Chapter 40. Containers and virtualization

Containers let an application team release at its own pace on top of a stable host. This chapter shows how OpenEmbedded builds both sides, the host with its engine and the container images, and what the split costs in size, updates, and compliance.

## Objectives

After this chapter, you can:

- Add a container engine to an image with `meta-virtualization`.
- Build an OCI image from recipes, and preload it on the target.
- Decide what belongs in the host and what belongs in a container.
- Keep the SBOM and the update process complete after the split.

The examples follow the `wrynose` branch of `meta-virtualization`. They were read in the sources of the layer, but not built for this course.

## 40.1 `meta-virtualization`: container engines and runtimes on the target

`meta-virtualization` holds the recipes for containers and for hypervisors such as KVM and Xen. It depends on OE-Core and on four layers of `meta-openembedded`: `meta-oe`, `meta-python`, `meta-networking`, and `meta-filesystems`.

```bash
# In the build directory, layers cloned next to openembedded-core
bitbake-layers add-layer ../layers/meta-openembedded/meta-oe
bitbake-layers add-layer ../layers/meta-openembedded/meta-python
bitbake-layers add-layer ../layers/meta-openembedded/meta-networking
bitbake-layers add-layer ../layers/meta-openembedded/meta-filesystems
bitbake-layers add-layer ../layers/meta-virtualization
```

The appends of the layer, including the kernel configuration, only act when the distro has the `virtualization` feature. This is the expected behavior of a compatible layer.

A container stack has several levels. Know which one you select:

| Level | Role | Recipes |
|---|---|---|
| Engine | Images, networks, storage, command line | `docker-moby`, `podman` |
| Supervisor | Keeps containers alive without a full engine | `containerd` |
| Runtime | Creates namespaces and cgroups, starts the process | `runc`, `crun` |
| Tools | Copy, inspect, and unpack images | `skopeo`, `umoci` |
| Orchestrator | Several nodes | `k3s` |

`CONTAINER_PROFILE` selects a consistent set of these components:

```bitbake
# conf/distro/acme.conf
DISTRO_FEATURES:append = " virtualization"
CONTAINER_PROFILE = "podman"

# recipes-acme/images/acme-image.bb
IMAGE_INSTALL:append = " packagegroup-podman"
```

With the `podman` profile, the runtime is `crun`, and `netavark` manages the network. Podman requires the distro features `seccomp` and `ipv6`. It has no permanent daemon, and systemd can manage its containers, which suits embedded devices. Docker is the better choice when the application team depends on its API or on existing Compose files.

Check the kernel. The appends add the options to `linux-yocto`, but a vendor kernel with its own `defconfig` does not get them. The usual missing parts are overlay file systems, cgroup controllers, bridge and `veth` network devices, and netfilter modules.

Virtual machines are a different tool. KVM or Xen gives a stronger isolation, for example to run an existing certified system next to Linux. It costs a second kernel, reserved memory, and more complex device sharing. Use it for isolation requirements, not for software packaging.

## 40.2 Building OCI images with OpenEmbedded

You can write a `Dockerfile` for the application and cross-build it with emulation. You can also build the container from the same recipes as the host. The second way gives you the same compiler flags, the same patches, the same SBOM, and no dependency on a public registry.

The class `image-oci` turns an image recipe into an OCI image. The layer has ready-made bases, `container-base` and `container-app-base`:

```bitbake
SUMMARY = "Acme agent, as a container"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COREBASE}/meta/COPYING.MIT;md5=3da9cfbcb788c80a0384361b4de20420"

# Sets IMAGE_FSTYPES, inherits image and image-oci, keeps the content minimal
require recipes-extended/images/container-base.bb

IMAGE_INSTALL:append = " acme-agent"

# Command that always runs, and its default arguments
OCI_IMAGE_ENTRYPOINT = "/usr/bin/acme-agent"
OCI_IMAGE_ENTRYPOINT_ARGS = "--foreground"
OCI_IMAGE_TAG = "2.3.0"
OCI_IMAGE_PORTS = "8443/tcp"
```

A container image recipe has no kernel, no init system, and no recommended packages. It still contains the C library and every library that the application needs.

The result is a directory in OCI layout in `tmp/deploy/images/<machine>/`, plus an archive of it. `skopeo` copies it to a registry:

```bash
# In tmp/deploy/images/<machine>/
skopeo copy oci:acme-agent-container-2.3.0-oci:2.3.0 \
    docker://registry.example.com/acme/agent:2.3.0
```

> **Note:** File names depend on the image name and the tag. List the deploy directory before you write a script.

A device often needs its containers at the first boot, without a network. The class `container-cross-install` puts OCI images into the storage of the engine at build time:

```bitbake
# Host image recipe
inherit container-cross-install

# <container recipe>:<engine>[:autostart]
BUNDLED_CONTAINERS = "acme-agent-container:podman:autostart"
```

The class runs the engine tools for the target architecture inside QEMU, and generates the unit that starts the container at boot. For a set of containers with its own version, or for images from a remote registry, the class `container-bundle` produces an installable package instead.

## 40.3 Host image and application container split

```mermaid
flowchart TD
    subgraph DEV["Device"]
        direction TB
        subgraph CT["Containers, updated often"]
            A1["acme-agent"]
            A2["acme-web"]
        end
        subgraph HOST["Host image, read-only, updated rarely"]
            ENG["Container engine and runtime"]
            HWS["Hardware services:<br/>modem, serial, GPIO, time"]
            UPD["Update client and watchdog"]
            KER["Kernel and boot firmware"]
        end
        DATA[("Data partition:<br/>container storage,<br/>application data")]
    end
    REG["Container registry"] -->|signed images| ENG
    OTA["Update server"] -->|signed bundles| UPD
    ENG --> A1
    ENG --> A2
    A1 -->|socket or D-Bus| HWS
    A1 --> DATA
    ENG --> DATA
    HWS --> KER
```

*Figure D40.1. Container-based product architecture.*

Rules that hold in practice:

- **The host owns the hardware.** Kernel, firmware, modem, time, and storage stay in the host. If a container needs `--privileged` to reach a device, move this function to a host service with a small interface.
- **The host is complete without containers.** It must boot, connect, update, and recover when every container is broken.
- **The containers own the business logic.** They change every week. The host changes every quarter.
- **The interface has a version.** Host services and containers are released separately, so an old container will meet a new host, and the reverse.
- **Storage is separated.** The engine writes to the data partition, never to the root filesystem. Limit its size, because old images accumulate.

Ask first if you need containers at all. They help with several application teams, third-party applications, or a much faster rhythm for applications. For one application by one team, a systemd service with sandboxing ([Section 35.4](../part-08-security-compliance/35-system-hardening.md)) and an A/B image update give isolation and updates with fewer parts.

## 40.4 Effects on SBOM, updates, and footprint

**SBOM.** The SBOM of the host image describes the host packages. Content that comes from elsewhere is invisible in it:

| Origin of the container | What describes its content |
|---|---|
| Built with OpenEmbedded | Its image recipe produces its own SPDX document, in the same format as the host |
| Built from a `Dockerfile` | A separate scanner, with another format and other names for the same packages |
| Third-party image | What the supplier delivers. Ask for it in the contract |

Release one inventory for each device configuration: host version, container digests, and one SBOM for each of them. A vulnerable OpenSSL can exist four times on the device: in the host and in three containers. Triage must find all of them ([Chapter 34](../part-08-security-compliance/34-vulnerability-management.md)).

**Updates.** You now operate two update channels, each with signatures, rollback, and monitoring. Refer to images by digest, not by a moving tag such as `latest`: only a digest makes a device state reproducible. Test the pairs of host and container versions that exist in the field.

**Footprint.** The engine, its runtime, and its network tools add tens of megabytes or more to the root filesystem. Measure it with the method of [Section 38.4](38-performance.md#384-footprint-reduction-kernel-libraries-and-packageconfig). Each container brings its own C library and libraries, unless containers share base layers. The start of the engine also adds to the boot time, so keep the functions with a boot time requirement in the host.

**Security.** A container is not a security boundary of the same strength as a virtual machine: all containers share the host kernel. Drop capabilities, run as a non-root user, use a read-only root filesystem in the container, and keep the seccomp profile enabled.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| The engine starts, but containers fail with a network or overlay error | Kernel options missing in a vendor kernel | Compare the configuration with the fragments of `meta-virtualization` |
| The kernel options of the layer have no effect | `virtualization` missing in `DISTRO_FEATURES` | Add it in the distro |
| `podman` cannot be built | `seccomp` or `ipv6` opted out | Restore the feature |
| The data partition fills up | Old images are never removed | Prune in the update procedure, and set a quota |
| A CVE is closed in the host, but a scan still finds it | The library also exists in a container | Triage all SBOMs of the device |
| The device cannot start after the loss of its registry | Containers fetched at boot | Preload them, and never pull in the boot path |

## Summary

- `meta-virtualization` provides engines, runtimes, and tools. The distro feature and the profile activate them.
- `image-oci` builds containers from the same recipes as the host, with the same licenses, patches, and SBOM.
- The host owns hardware, updates, and recovery. Containers own fast-changing logic.
- The split doubles the update channels and the inventories. Take it when the organization needs it.

This chapter has no lab. The capstone ([Chapter 41](../part-10-capstone/41-industrial-gateway.md)) discusses the choice for a gateway.

## Review questions

1. Why does adding `meta-virtualization` to `bblayers.conf` not change the kernel configuration?
2. Give two advantages and one disadvantage of building the application container with OpenEmbedded instead of a `Dockerfile`.
3. A container needs access to a serial port and to the modem. Describe two designs, and select one.
4. Why must a device refer to container images by digest?
5. A CVE affects OpenSSL. List the places to check on a device with a host and three containers, and the documents that you use.
