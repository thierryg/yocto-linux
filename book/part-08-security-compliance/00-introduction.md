# Part VIII: Security and compliance

A product must meet conditions that a prototype can ignore: license terms, known vulnerabilities, hostile users, and regulations. This part shows what the build system does for each of them, and what remains for your organization. The baseline is Yocto Project 6.0 (Wrynose).

It is for engineers who prepare a product for release or maintain one in the field, and for the people who answer security questions from customers. You need images, layers, and distro configuration ([Part IV](../part-04-layers-distro-machine-image/00-introduction.md)), and the boot chain ([Chapter 23](../part-05-bsp-boot/23-boot-chain.md)) for Chapters 36 and 37.

## Chapters

- [Chapter 32. License compliance](32-license-compliance.md): license metadata, policy, manifests, and source delivery.
- [Chapter 33. SBOM](33-sbom.md): the SPDX 3.0 output of OE-Core, how to read it, and how to deliver it.
- [Chapter 34. Vulnerability management](34-vulnerability-management.md): CVE analysis, triage, backports, and the EU Cyber Resilience Act.
- [Chapter 35. System hardening](35-system-hardening.md): compiler flags, production images, credentials, sandboxing, and kernel options.
- [Chapter 36. Verified boot and data protection](36-verified-boot.md): chain of trust, signed FIT images, `dm-verity`, encryption, and keys.
- [Chapter 37. OTA updates](37-ota-updates.md): update models, tools, integration, rollback, and rollout.

## Labs

- [Lab 15. SBOM and CVE triage](../../labs/lab-15-sbom-cve/README.md), after Chapters 33 and 34.
- [Lab 16. Signed FIT image and `dm-verity`](../../labs/lab-16-signed-fit-verity/README.md), after Chapter 36.
- [Lab 17. A/B update with rollback](../../labs/lab-17-ab-update/README.md), after Chapter 37.

Chapters 32 to 34 form one block about compliance, and Chapters 35 to 37 another one about protection. You can read them independently. Labs 16 and 17 compile a kernel, so start their builds early.

> **Note:** Licenses and regulations need a lawyer. The text describes engineering practice and is not legal advice.
