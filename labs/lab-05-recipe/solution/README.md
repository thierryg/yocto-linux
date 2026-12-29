# Lab 5. Solution

Files: [boardinfo_1.0.bb](recipes-training/boardinfo/boardinfo_1.0.bb) and the source archive next to it. To use them:

```bash
cp -r $LABS/lab-05-recipe/solution/recipes-training/boardinfo $LABS/meta-training/recipes-training/
```

## Answers

1. `CC = gcc` calls the compiler of the host. `CFLAGS` and `LDFLAGS` hide the values of the build system. `PREFIX = /usr/local` is a path that no package takes. `WITH_JSON = 0` is harmless, but you have to replace it in Step 4.

2. `do_populate_lic` fails with the `license-checksum` QA error. A recipe that fetches files needs `LIC_FILES_CHKSUM`. With the wrong checksum, the same task prints the license text and the right value.

3. The default is `S = "${UNPACKDIR}/${BP}"`, and `BP` is `boardinfo-1.0`. The archive contains a directory with this name.

4. The makefile called `gcc` of the host, and produced a program for `x86_64`. `do_compile` and `do_install` do not look at the result. The `objcopy` of the cross toolchain does, when `do_package` extracts the debug information: *Unable to recognise the architecture of the input file*. A shell script or a static data file for the wrong target would not be detected at all.

5. An assignment in a makefile has priority over the environment. A variable on the command line has priority over both.

6. `PREFIX = /usr/local` causes `installed-vs-shipped`: no package takes files in `/usr/local`. This error stops `do_package`, so `do_package_qa` does not run yet. `LDFLAGS =` then causes `ldflags`: the program was linked without the options of the distro.

   ```bitbake
   EXTRA_OEMAKE = "'CC=${CC}' 'CFLAGS=${CFLAGS}' 'CPPFLAGS=${CPPFLAGS}' 'LDFLAGS=${LDFLAGS}' \
                   'PREFIX=${prefix}' 'SYSCONFDIR=${sysconfdir}'"
   ```

   `SYSCONFDIR` has the right value already. Pass it anyway, because the path is also compiled into the program, and a distro may change it.

7. `inherit pkgconfig`. The class adds `pkgconf-native` to `DEPENDS`, and the environment of the task points it at the target sysroot. Without it, the shell reports `pkg-config: No such file or directory`, but `make` continues with empty options. The compiler finds the header, because it is in the target sysroot, and the linker then fails with `undefined reference to json_object_new_object`. The first message in the log is the useful one.

   ```bitbake
   PACKAGECONFIG ??= "json"
   PACKAGECONFIG[json] = "WITH_JSON=1,WITH_JSON=0,json-c"
   ```

   The third field adds `json-c` to `DEPENDS` only when the feature is enabled. A plain makefile recipe must add `${PACKAGECONFIG_CONFARGS}` to `EXTRA_OEMAKE` itself. Classes such as `cmake` do it for you.

8. From the ELF file. `do_package` reads the `NEEDED` entry of the program, finds which package provides `libjson-c.so.5`, and writes the dependency. `oe-pkgdata-util` shows the name used in the recipe, `json-c`. The package file contains `libjson-c5`, because the `debian` class renames library packages when they are written.

## Why the archive is in the layer

The lab uses `file://` so that it works without a server. A real recipe has the address of the release and a `sha256sum`:

```bitbake
SRC_URI = "https://www.example.com/releases/${BP}.tar.gz"
SRC_URI[sha256sum] = "..."
```
