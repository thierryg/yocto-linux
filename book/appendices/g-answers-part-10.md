# Appendix G.10. Answers to the review questions of Part X

## Chapter 41

1. If the kernel hangs or the power fails, no later code can change the counter. When the counter is saved first, each failed start costs an attempt, and the device leaves the broken slot after a limited number of tries.
2. It misses an update that starts correctly but whose application does not work: a missing library, a data format that it cannot read, or a denied permission. The slot is marked as good, and nothing rolls back.
3. The slot selection script, the U-Boot environment fragment, the layout, and the common part of `system.conf` move from the product layer to `meta-acme`. The compatible string, the application, its health check, and the tests stay in each product layer.
4. The device trusts the CA. If the signing key is lost or leaked, the company issues a new signing certificate from the same CA and revokes the old one. If the device trusted the signing certificate directly, the replacement would need an update signed with the compromised key.
5. The SBOM shows if the library is in the release and in which version. The package manifest shows if the affected package is really in the image. The recorded revisions and archived sources rebuild the release with the patch. The test bench updates a device from 1.0.0, and the new CVE report records the fix. The signed bundle is then published in stages.
