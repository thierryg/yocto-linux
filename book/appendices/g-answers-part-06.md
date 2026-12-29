# Appendix G.6. Answers to the review questions of Part VI

## Chapter 27

1. The tools of the SDK must run on workstations with other distributions, whose C library may be older. They bring their own library and depend only on the kernel. The installer writes the final path of the dynamic loader and of the libraries into the binaries, because this path cannot be relative.
2. `protoc` runs on the workstation: add `nativesdk-protobuf-compiler` to `TOOLCHAIN_HOST_TASK`. The library runs on the target, and the build needs its headers: add `protobuf-dev` to `TOOLCHAIN_TARGET_TASK`, or better, install `protobuf` in the image so that the SDK follows.
3. The SDK can contain more than the image, for example through `TOOLCHAIN_TARGET_TASK`, or the target runs an older image than the one of the SDK. Compare the target manifest of the SDK with the manifest of the image on the device.
4. The environment script puts `-O2` in `CFLAGS`, and CMake adds its own `-g` for the Debug type without replacing the optimization. Set the flags of the Debug type to `-Og -g`, because the last `-O` option wins.
5. Very little: a fixed set of tools and revisions in one installer, without a separate checkout of the layers. With access to the layers, `devtool` in a normal build directory does the same and stays closer to CI.
6. The SDK of 3.0. A program linked against older libraries runs with newer versions that keep compatibility, but not the other way round: symbol versions of a newer C library do not exist on the old image. Test the binary on both images.

## Chapter 28

1. `set sysroot` is missing. GDB then reads the libraries from the target, and these files are stripped, so it finds no names or line numbers.
2. GDB compares the build ID of the binary with the one of the symbols. A new build with another compiler, other flags, or another version of a dependency gives other addresses and another ID. Only the debug file system archived with the release is certain to match.
3. It writes the configuration of the IDE: build presets that call the cross compiler directly, tasks for deployment, and debug configurations with the correct sysroot and source paths. The daily loop then works without BitBake.
4. Start with a tracer that records scheduling and interrupts with low overhead over a long time, such as LTTng, or `ftrace` with a ring buffer that stops at the event. `strace` stops the process at each system call. This changes the timing, and it does not show what the kernel does between the calls.
5. BitBake filters the environment and sets the `PATH` to the native sysroot and to `HOSTTOOLS`, and it exports the variables of the recipe, such as the compiler flags. `run.do_<task>` in `${WORKDIR}/temp` shows all of them.
6. It must send the exact version of the image, so that you can select the matching debug file system. The dump contains the memory of the process, which can include keys, passwords, and personal data.
