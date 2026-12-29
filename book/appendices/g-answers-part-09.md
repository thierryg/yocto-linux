# Appendix G.9. Answers to the review questions of Part IX

## Chapter 38

1. Look at the chart of `pybootchartgui` from the buildstats. Long periods with one or two tasks show a serial chain, such as LLVM or the kernel. Low CPU with high I/O wait shows that the storage is the limit. In both cases, more threads do not help.
2. A fixed low value wastes the host when it is idle, and does not protect it when other users load it. Pressure limits react to the real state: BitBake starts new tasks only when the host can take them.
3. `blame` lists durations, not dependencies. The slow service runs in parallel and your application does not wait for it. `systemd-analyze critical-chain` with the name of your unit shows what it waits for.
4. The list shows which packages take the space, and often one unneeded package explains most of it. Removing it has no side effect on the others. `-Os` rebuilds everything, saves an unknown amount, and changes the performance.
5. Which load was running? How long did the test last, and at which temperature? Which kernel, configuration, and hardware revision were used? The options of `cyclictest`, such as the priority and the memory lock, are also a good question.

## Chapter 39

1. Plan A migrates to 6.0 in 2027 and to the next LTS around 2029: two small steps, each with margin, but two validations. Plan B stays on 5.0 until the LTS expected in 2028 and moves directly to it: one validation, but the support of 5.0 ends in April 2028, so there is almost no overlap. Plan B has a much higher schedule risk.
2. The guide of a release only lists the changes since the previous release. The path from 5.0 to 6.0 crosses 5.1, 5.2, and 5.3, and the most frequent change, `UNPACKDIR`, comes from 5.1 and 5.3.
3. In 6.0, the line gives these two features plus all the defaults of OE-Core, such as `x11`, `wayland`, and `bluetooth`. In 5.0, only the few backfill features were added. Set `DISTRO_FEATURES_OPTED_OUT = "*"`, and write the complete list yourself.
4. References to generated files and directories, and not to files of `SRC_URI`. Examples: a file that `do_compile` writes to `${WORKDIR}/generated`, and `${WORKDIR}/deploy`, or a `sed` expression that removes the build path from an output file.
5. Compare the package list with `buildhistory`: it detects features and dependencies that appeared. Check persistent logs and data after a reboot: it detects the volatile `/var/log`. Test the update from the version in the field, and the rollback: it detects configuration formats and network names that changed.
6. The next release would lose the fix, and users who upgrade would get the problem back. The rule is `master` first, then the newer stable branches, then the older ones.

## Chapter 40

1. The appends of the layer test the distro feature `virtualization`. Without it, they change nothing, which is the rule for a compatible layer.
2. Advantages: the same patches, compiler flags, and SBOM format as the host, and no dependency on a public registry. Disadvantage: the application team must work with recipes, and cannot use the packages and the habits of a common base image.
3. First design: pass the device nodes to the container and give it the needed rights. Second design: a host service owns the hardware and offers a socket or a D-Bus interface. Select the second one when the modem is also used by the host or by other containers: the container stays unprivileged. For a single serial port with one user, passing this one device is acceptable.
4. A tag can move to another image, so two devices with the same configuration can run different software. A digest identifies the content, which also makes the SBOM and the rollback reliable.
5. The host image and each of the three containers can have their own copy. Use the SBOM of the host release, and the SBOM of each container digest that is deployed. Statically linked copies only appear if the producer of the image declares them.
