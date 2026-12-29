# Chapter 16. Language ecosystems

Modern languages come with their own package manager, which expects to download code while it builds. BitBake forbids exactly that. This chapter shows how each ecosystem is brought back to declared, verified, and offline sources.

## Objectives

After this chapter, you can:

- Pick the Python class from the `pyproject.toml` of a project.
- Package a Rust or a Go program with all its dependencies in `SRC_URI`.
- Choose a workable method for Node.js on 6.0.
- Judge what a language does to reproducibility, license compliance, and the SBOM.

## 16.1 Python: `setuptools3`, `python_pep517`, and related back ends

A Python project names its build back end in `pyproject.toml`. Each back end has a class:

| `build-backend` | Class |
|---|---|
| No `pyproject.toml`, or only `setup.py` | `setuptools3` |
| `setuptools.build_meta` | `python_setuptools_build_meta` |
| `flit_core.buildapi` | `python_flit_core` |
| `poetry.core.masonry.api` | `python_poetry_core` |
| `hatchling.build` | `python_hatchling` |
| `pdm.backend` | `python_pdm` |
| `mesonpy` | `python_mesonpy` |
| `maturin` (Rust extension) | `python_maturin` |

All of them are thin layers on `python_pep517`. That class builds a wheel without build isolation, so the back end comes from the native sysroot and not from the Internet. It then unpacks the wheel into `${D}`. If you inherit `setuptools3` for a project with another back end, `do_check_backend` reports it (`pep517-backend`, a warning by default).

```bitbake
SUMMARY = "Client for the Acme telemetry service"
LICENSE = "Apache-2.0"
LIC_FILES_CHKSUM = "file://LICENSE;md5=..."

SRC_URI[sha256sum] = "..."

inherit pypi python_hatchling

RDEPENDS:${PN} += " \
    python3-json \
    python3-logging \
    python3-requests \
"
```

`pypi` computes `SRC_URI` and `S` from the recipe name: `python3-acme-telemetry_1.4.0.bb` fetches `acme-telemetry`. Set `PYPI_PACKAGE` if the archive uses another spelling, often an underscore.

Runtime dependencies are the weak point of Python recipes. Nothing scans the `import` lines during the build, and a missing module appears on the device, sometimes in a rare code path. Two facts help:

- The standard library is split into packages: `python3-json`, `python3-logging`, `python3-asyncio`, and many more. `python3-core` is only the minimum. During development, install `python3-modules` to get all of them, and make the list precise later.
- `recipetool create` reads the metadata and the imports, and proposes a list.

Run the test suite of the module on the target with `ptest`. It is the only convincing check.

## 16.2 Rust: `cargo`, crate fetching, and `cargo-update-recipe-crates`

`Cargo.lock` lists every crate with its version and checksum. The recipe repeats this list, so that the BitBake fetcher downloads the crates:

```bitbake
SUMMARY = "Acme protocol gateway"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://LICENSE;md5=..."

SRC_URI = "git://git.example.com/acme-gw.git;protocol=https;branch=main"
SRCREV = "..."

inherit cargo cargo-update-recipe-crates

require ${BPN}-crates.inc
```

You do not write the list by hand:

```bash
# In the build directory
touch ../meta-acme/recipes-acme/acme-gw/acme-gw-crates.inc
bitbake -c update_crates acme-gw
```

The task reads each `Cargo.lock` in the sources and writes the include file next to the recipe:

```bitbake
SRC_URI += " \
    crate://crates.io/libc/0.2.169 \
    crate://crates.io/serde/1.0.217 \
"
SRC_URI[libc-0.2.169.sha256sum] = "..."
SRC_URI[serde-1.0.217.sha256sum] = "..."
```

`devtool upgrade` runs this task by itself. For other upgrades, run it again each time `Cargo.lock` changes.

At build time, the class writes a Cargo configuration that replaces crates.io with the local directory, and passes `--frozen`. Cargo then neither uses the network nor changes the lock file. If the list is incomplete, the build stops with a crate that it cannot find.

Points to watch:

- A crate from a Git repository is not in the generated list. Add a `git://` entry to `SRC_URI` yourself, and tell Cargo where the copy is with `EXTRA_OECARGO_PATHS`.
- A project without a committed `Cargo.lock` cannot be reproduced. Ask upstream, or add the file with a patch.
- A `-sys` crate wraps a C library. Some of them compile a private copy when they do not find it, so you ship an old OpenSSL without knowing. Add the library to `DEPENDS`, inherit `pkgconfig`, and check `log.do_compile`.
- The standard library comes from `libstd-rs`, which is built for the target. The first Rust recipe is therefore expensive.

## 16.3 Go: `go-mod` and offline module fetching

`go.mod` states version requirements, and `go.sum` holds the checksums. The method has the same shape as for Rust:

```bitbake
SRC_URI = "git://git.example.com/acme-agent.git;protocol=https;branch=main;destsuffix=${GO_SRCURI_DESTSUFFIX}"
SRCREV = "..."

GO_IMPORT = "git.example.com/acme-agent"
GO_INSTALL = "${GO_IMPORT}/cmd/acme-agent"

inherit go-mod go-mod-update-modules

require ${BPN}-go-mods.inc
require ${BPN}-licenses.inc
```

`GO_IMPORT` is the module path in `go.mod`, and `GO_SRCURI_DESTSUFFIX` puts the sources where Go expects them. `GO_INSTALL` selects the programs to build. By default, the class builds everything in the module.

```bash
# In the build directory, with network access
bitbake -c update_modules acme-agent
```

`do_update_modules` runs `go list` on the packages that the program really needs. It writes two files: the `gomod://` entries with their checksums, and the licenses of all the modules. The second file makes Go recipes better documented than most others. It adds to `LICENSE` and to `LIC_FILES_CHKSUM`, so a license change in a dependency stops the build. Before the first run, create both files, empty, because the recipe requires them.

The entries fill the module cache of Go (`GOMODCACHE`) in `do_unpack`:

```bitbake
SRC_URI += "\
    gomod://github.com/spf13/cobra;version=v1.8.1;sha256sum=... \
    gomod://golang.org/x/sys;version=v0.26.0;mod=1;sha256sum=... \
"
```

With `mod=1`, only the `go.mod` file of a module is fetched, because Go needs it to resolve versions but not to compile.

If upstream commits a `vendor/` directory, none of this is necessary: Go finds everything in the sources. The recipe is short, but you have to list the licenses of the vendored modules yourself.

> **Legacy LTS (5.0):** Scarthgap has neither the `gomod` fetcher nor `go-mod-update-modules`. Recipes there use `go-vendor`, a committed `vendor/` directory, or network access in `do_compile`. Replace the last one first when you migrate.

## 16.4 Node.js: vendoring options on 6.0, where the npm fetchers are disabled, and their return in 6.1

The `npm://` and `npmsw://` fetchers exist in BitBake 2.18, but they refuse to work. A recipe that uses one is skipped, with the message *The npm fetcher has been disabled due to security issues and there is no maintainer to address them*. The `npm` class and the older instructions for `devtool add` with an npm address depend on them.

Three options remain on 6.0:

| Option | How | Good for | Cost |
|---|---|---|---|
| Bundle in upstream CI | A bundler writes one JavaScript file, and the recipe installs it | Your own applications | The bundle hides its components from the SBOM |
| Vendor archive | `npm ci --omit=dev --ignore-scripts` in a controlled job, then archive `node_modules/` | Applications with many modules | You host and refresh the archive |
| Backport of the fixed fetchers | Take the change from the 6.1 development line | Teams with many npm recipes | You maintain BitBake changes yourself |

For the first option, the recipe has nothing special:

```bitbake
SUMMARY = "Acme local web interface"
LICENSE = "MIT & ISC"
LIC_FILES_CHKSUM = "file://THIRD-PARTY-LICENSES.txt;md5=..."

SRC_URI = "https://artifacts.example.com/acme-ui/${BP}.tar.gz"
SRC_URI[sha256sum] = "..."

inherit allarch systemd

SYSTEMD_SERVICE:${PN} = "acme-ui.service"

do_configure[noexec] = "1"
do_compile[noexec] = "1"

do_install() {
    install -D -m 0644 ${S}/server.js ${D}${libexecdir}/acme-ui/server.js
    install -D -m 0644 ${S}/acme-ui.service ${D}${systemd_system_unitdir}/acme-ui.service
}

RDEPENDS:${PN} = "nodejs"
```

The archive is an input like any other: it has a checksum, and the CI job that produces it must be reproducible. Keep `package-lock.json` in the archive, and give it to a scanner, because the SBOM of the image sees only one component.

A module with native code (`binding.gyp`) breaks the first two options, because the archive contains objects for the wrong processor. Replace the module, or compile it in the recipe with the cross compiler. `--ignore-scripts` finds such modules early: they stop working without their install script.

`nodejs` itself is in `meta-oe`, not in OE-Core.

> **Next release (6.1):** The `npm` and `npmsw` fetchers are enabled again, with checksums that come from `SRC_URI`. Recipes written for releases before 6.0 need these checksums. Test the migration before you give up a method that works.

The general advice for a gateway or a controller: if the interface is served to a browser, only the build needs Node.js. Build it outside, and install static files. The device then has no Node.js runtime to maintain.

## 16.5 Effects on reproducibility, licensing, and SBOM quality

```mermaid
flowchart TD
    A["Application with<br/>language dependencies"] --> B{{"Which language?"}}
    B -->|Python| P["One recipe per module<br/>class from pyproject.toml"]
    B -->|Rust| R["Cargo.lock<br/>bitbake -c update_crates"]
    B -->|Go| G["go.mod, go.sum<br/>bitbake -c update_modules"]
    B -->|Node.js| N["Bundle or vendor archive<br/>made in CI"]
    P --> S["SRC_URI with sha256sum"]
    R -->|"crate://"| S
    G -->|"gomod://"| S
    N -->|"https://"| S
    S --> F["do_fetch: the only step<br/>with network access"]
    F --> D["DL_DIR and source mirror"]
    D --> C["do_compile: offline"]
```

*Figure D16.1. Offline dependency resolution by language.*

The four paths end at the same point: every byte is in `SRC_URI`, with a checksum. The effects are different:

| | Python | Rust | Go | Node.js (6.0) |
|---|---|---|---|---|
| Unit in the build | One recipe per module | One recipe, many crates | One recipe, many modules | One archive |
| One version for the product | Yes | No, each program has its own | No | No |
| License of dependencies | In each recipe | By hand | Generated | By hand |
| Visible to CVE tools | Each recipe | Through the source list | Through the source list | No |
| Update of a vulnerable dependency | Update one recipe | Update the lock file of each program | Update `go.mod` of each program | Rebuild each archive |

**Reproducibility.** Pinned sources are only the first half. Rust and Go programs can contain build paths. The classes remove them (`-trimpath` for Go, prefix maps for Rust), and the `buildpaths` QA check finds what remains.

**Licensing.** With static linking, the licenses of all the dependencies apply to your binary. A Rust program with 200 crates typically has a long list of permissive licenses, and each one requires its text. The recipe-level `LICENSE` must state them. Tools such as `cargo-deny` or `cargo-about` produce the list, and somebody must review it. [Chapter 32](../part-08-security-compliance/32-license-compliance.md) covers the obligations.

**Vulnerabilities.** A C library is fixed once, and all programs use the new version. A vulnerable crate must be updated in each program that contains it. For a product that is supported for ten years, this is a real cost. Count the lock files before you count the features.

Before you accept a new language in a product, ask who will update its dependencies in five years. The answer matters more than the recipe.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `inherits setuptools3 but has pyproject.toml with ...` | Wrong Python class | Use the class of the named back end |
| `ModuleNotFoundError` on the target | Missing `RDEPENDS`, often from the standard library | Add `python3-<module>`. Run the ptest |
| Cargo: `no matching package named ... found` | The crate list is older than `Cargo.lock` | `bitbake -c update_crates` |
| Go: `dial tcp: lookup proxy.golang.org` | A module is missing from the list | `bitbake -c update_modules` |
| `The npm fetcher has been disabled` | A recipe with `npm://` or `npmsw://` on 6.0 | Choose an option from Section 16.4 |
| A Rust program contains an old OpenSSL | A `-sys` crate compiled its own copy | Add the library to `DEPENDS`, and disable the `vendored` feature |

## Summary

- Python modules are normal recipes. The back end selects the class, and runtime dependencies are your responsibility.
- Rust and Go recipes carry a generated list of sources with checksums. Generate it again at each upgrade.
- On 6.0, Node.js code enters the build as an archive made elsewhere.
- The build is offline for all of them. The differences are in licenses, SBOM quality, and the cost of security updates.

This chapter has no lab. For practice, run `devtool add` on a small Rust or Python project that you know, and compare the draft with the recipes in this chapter.

## Review questions

1. A Python project has a `pyproject.toml` with `build-backend = "poetry.core.masonry.api"`. Which class do you inherit, and what happens if you use `setuptools3`?
2. Why does a Rust recipe need the list of crates when `Cargo.lock` already has the versions and checksums?
3. A CVE affects a crate used by four of your programs. Compare the work with the same case for a shared C library.
4. Your web interface is a React application served by a small C program. Where does Node.js belong in this design?
5. A colleague sets `do_compile[network] = "1"` in a Go recipe because it is faster. Give three consequences.
