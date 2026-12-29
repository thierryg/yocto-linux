# Chapter 8. Fetchers and source management

Every build starts with sources, and a build that cannot get them again is not reproducible. This chapter explains how BitBake downloads, checks, and mirrors sources, and how to work with private repositories and offline hosts.

## Objectives

After this chapter, you can:

- Write a `SRC_URI` for archives, Git repositories, and local files.
- Predict where BitBake looks for a source, and in which order.
- Pin Git sources so that the same input always gives the same build.
- Give access to private sources without writing secrets in metadata.
- Prepare and test a build without network access.

## 8.1 `SRC_URI` syntax, parameters, and checksums

`SRC_URI` is a list of URLs separated by white space. Each URL has parameters after a semicolon:

```bitbake
SRC_URI = "https://downloads.example.com/libfoo-${PV}.tar.gz \
           git://git.example.com/plugins.git;protocol=https;branch=main;name=plugins;destsuffix=plugins \
           file://0001-fix-cross-build.patch \
           file://libfoo.service \
           "
SRC_URI[sha256sum] = "0d1c6a4e2f8b7395a1c4e6d8f0b2937586a4c1e3d5f7092b4d6f8a0c2e4b6d81"
SRCREV_plugins = "3f2a9c7d5e1b8046a2c4e6f80b1d3f5a7c9e0b24"
```

The scheme selects the **fetcher**, a Python class in `bitbake/lib/bb/fetch2/`:

```mermaid
classDiagram
    class Fetch {
        +urls
        +download()
        +unpack(root)
        +checkstatus()
    }
    class FetchData {
        +type
        +host
        +parm
        +localpath
        +revision
    }
    class FetchMethod {
        +supports(ud, d)
        +urldata_init(ud, d)
        +need_update(ud, d)
        +download(ud, d)
        +unpack(ud, root, d)
        +checkstatus(...)
    }
    class Others["Svn, Hg, S3, ..."]
    Fetch *-- FetchData : one per URL
    FetchData --> FetchMethod : method
    FetchMethod <|-- Local
    FetchMethod <|-- Wget
    FetchMethod <|-- Git
    FetchMethod <|-- Others
    Wget <|-- Crate
    Wget <|-- GoMod
    Git <|-- GitSM
    Git <|-- GoModGit
```

*Figure D8.1. Fetcher class hierarchy.*

These parameters are the most useful:

| Parameter | Applies to | Effect |
|---|---|---|
| `name` | All | Links the URL to its checksum or to its `SRCREV` |
| `downloadfilename` | HTTP and similar | File name in `DL_DIR`, when the URL ends with a generic name |
| `subdir` | All | Unpack into this folder |
| `unpack=0` | Archives | Keep the archive as it is |
| `striplevel` | Archives and patches | Remove leading path components |
| `apply=yes` or `no` | Local files | Treat as a patch, or not |
| `branch`, `protocol`, `destsuffix` | Git | Section 8.3 |

`do_fetch` stores downloads in `DL_DIR`. `do_unpack` puts them in `UNPACKDIR`. Set `DL_DIR` outside the build directory and share it between builds. BitBake uses locks, so parallel builds are safe.

**Checksums.** Every HTTP download needs a `sha256sum`. Leave it out on purpose when you write a recipe: BitBake stops and prints the correct line for you.

> **Warning:** The printed value is only the checksum of what you received. Compare it with the value or the signature that the project publishes before you copy it.

If a checksum does not match, BitBake renames the file to `<name>_bad-checksum_<value>` and tries the next source. This is often an HTML error page with the status 200, or an upstream archive that somebody generated again. Look at the file before you change the recipe.

A `file://` source has no checksum in the recipe. Its content goes into the signature of `do_fetch`, so an edit triggers a rebuild (Section 9.2).

> **Next release (6.1):** BitBake 2.18 disables the `npm://` and `npmsw://` fetchers for security reasons, and a recipe that uses them is skipped. Release 6.1 enables them again. Release 5.0 is not affected.

## 8.2 Fetch order: `PREMIRRORS`, upstream, then `MIRRORS`

For each URL, BitBake tries the following places:

1. `DL_DIR`: if the file and its `.done` stamp exist, and the checksum matches, nothing is downloaded.
2. `PREMIRRORS`: normally the mirror of your organization.
3. The URL in `SRC_URI`.
4. `MIRRORS`: public archives, used after a failure upstream.

```mermaid
sequenceDiagram
    participant T as do_fetch
    participant L as DL_DIR
    participant P as PREMIRRORS
    participant U as Upstream
    participant M as MIRRORS
    T->>L: File, stamp, and checksum correct?
    alt Yes
        L-->>T: Use the local file
    else No
        T->>P: Try each matching entry
        alt Found
            P-->>T: File
        else Not found
            T->>U: Download the original URL
            alt Success
                U-->>T: File
            else Failure or bad checksum
                T->>M: Try each matching entry
                M-->>T: File, or a fatal error
            end
        end
        T->>T: Verify the checksum
        T->>L: Store the file and its stamp
    end
```

*Figure D8.2. A fetch with mirror fallback.*

Both variables hold pairs: a regular expression for the original URL, and a replacement. OE-Core provides a class for the usual case, one HTTP server that holds all files:

```bitbake
# conf/site.conf
INHERIT += "own-mirrors"
SOURCE_MIRROR_URL = "https://mirror.example.com/yocto-sources"
```

You can also write the pairs yourself:

```bitbake
PREMIRRORS:prepend = "\
    git://github.com/.*  git://git.example.com/mirrors/PATH;protocol=https \
    https?://.*/.*       https://mirror.example.com/yocto-sources/ \
"
```

BitBake replaces `PATH`, `HOST`, `BASENAME`, and `TYPE` with parts of the original URL. The checksum of the recipe also applies to a file from a mirror, so a bad mirror cannot change an archive without notice.

OE-Core sets `MIRRORS` to the source mirror of the Yocto Project and to several public archives. This keeps many old releases buildable after an upstream site disappears. Do not rely on it for a product: your own sources are not there, and you do not control its lifetime.

To control where BitBake can connect, set a list of hosts. BitBake skips the others:

```bitbake
BB_ALLOWED_NETWORKS = "*.example.com downloads.yoctoproject.org"
```

## 8.3 Git details: `SRCREV`, `AUTOREV`, `tag=`, shallow clones, LFS, and submodules

A minimal Git source has a branch, a protocol, and a commit:

```bitbake
SRC_URI = "git://git.example.com/acme/sensord.git;protocol=https;branch=main;tag=v${PV}"
SRCREV = "8c1e5a90d7b34f26a1e0c9d8b7f6a5e4d3c2b1a0"
```

- `branch` is mandatory. BitBake checks that the commit is on this branch. A force push on the server can therefore break the fetch. For a commit that is on no branch, such as one reachable only through a tag, use `nobranch=1`.
- `SRCREV` must be a full commit hash. A name such as `v1.4` forces BitBake to contact the server in each parse, and the result can change.
- `tag=` adds a check. If the tag does not point to `SRCREV`, the build stops. This finds a version update in which somebody forgot to change `SRCREV`, and a tag that was moved upstream.

> **Legacy LTS (5.0):** A missing `branch` gives only a warning in release 5.0, and BitBake uses `master`.

BitBake keeps a bare clone in `DL_DIR/git2/`. `do_unpack` creates the working copy from it, in the folder set by `destsuffix`. The default is `${BP}`, which matches the default value of `S`.

**Several repositories.** Give each URL a `name`, set `SRCREV_<name>` for each, and set `SRCREV_FORMAT`:

```bitbake
SRC_URI = "git://git.example.com/app.git;protocol=https;branch=main;name=app \
           git://git.example.com/proto.git;protocol=https;branch=main;name=proto;destsuffix=${BP}/proto"
SRCREV_app = "..."
SRCREV_proto = "..."
SRCREV_FORMAT = "app_proto"
```

**`AUTOREV`.** `SRCREV = "${AUTOREV}"` builds the newest commit of the branch. BitBake asks the server in each parse, and the recipe is never in the parse cache. Two builds of the same metadata can give different images. Limit it to developer builds, for example in `local.conf`:

```bitbake
SRCREV:pn-sensord = "${AUTOREV}"
```

**Shallow clones.** The history of a large project can take gigabytes. `BB_GIT_SHALLOW = "1"` makes BitBake use a clone that contains only the required commits, with `BB_GIT_SHALLOW_DEPTH` commits of history. OE-Core enables this for a few very large sources, such as `glibc` and `binutils`. The usual price is that `git describe` and `git log` see little history.

**Submodules.** `git://` ignores them. `gitsm://` downloads them recursively, at the commits recorded in the main repository. License information and vulnerability checks then see only one source. For important components, prefer separate recipes.

**LFS.** BitBake downloads Git LFS objects in `do_fetch` if the repository uses them. The host needs `git-lfs`. Set `lfs=0` if the build does not need these files.

## 8.4 Private sources: SSH, tokens, and `netrc` without leaking credentials

A secret in `SRC_URI` appears in the recipe, in the logs, in `bitbake -e`, in the signature files, in buildhistory, and in the SBOM. Treat it as public. For this reason, the Git fetcher does not support a password in the URL.

The rule is simple: metadata says **where** the source is, and the host knows **how** to authenticate.

| Method | Metadata | On the host |
|---|---|---|
| SSH | `git://git@git.example.com/acme/app.git;protocol=ssh;branch=main` | A key in the SSH agent, or `~/.ssh/config` |
| HTTPS token for Git | `git://git.example.com/acme/app.git;protocol=https;branch=main` | `~/.netrc`, or a Git credential helper |
| HTTPS archive | `https://files.example.com/fw-1.4.tar.gz` | `~/.netrc` |

An SSH URL copied from a web page, `git@host:group/app.git`, does not work. Replace the colon with a slash, as in the table.

```text
# ~/.netrc, with mode 0600
machine git.example.com
login ci-reader
password <token>
```

Good practice for CI:

- Use a token that can only read, only the necessary repositories, with a short lifetime.
- Write `~/.netrc` at the start of the job from the secret store, and remove it at the end.
- Pin the SSH host keys in `known_hosts`. Never disable the host key check.
- Publish `DL_DIR` only to people who can read the private sources: it contains them.

`do_fetch` receives a few variables from the user, among them `HOME`, `SSH_AUTH_SOCK`, `GIT_SSH_COMMAND`, and the proxy settings. No other task needs them.

> **Warning:** The HTTP fetcher accepts `https://user:password@host/`, and passes both values on the command line of `wget`. They are then visible in the process list and in the logs. Do not use them.

## 8.5 Offline builds: `BB_NO_NETWORK`, `BB_FETCH_PREMIRRORONLY`, and source mirrors

Three variables control access to the network:

| Setting | Effect |
|---|---|
| `BB_NO_NETWORK = "1"` | The fetcher does not use the network. All sources must be in `DL_DIR` or in a `file://` mirror |
| `BB_FETCH_PREMIRRORONLY = "1"` | Only `PREMIRRORS` are allowed. This proves that your mirror is complete |
| `BB_ALLOWED_NETWORKS` | Only the listed hosts are allowed |

To create a mirror:

```bitbake
# local.conf of the build that fills the mirror
BB_GENERATE_MIRROR_TARBALLS = "1"
```

```bash
# Download everything that the image needs, without a build
bitbake --runall=fetch training-image

# Copy the files. Leave out the Git clones and the stamps.
rsync -a --exclude 'git2/' --exclude 'svn/' --exclude '*.done' --exclude '*.lock' \
    downloads/ mirror.example.com:/srv/yocto-sources/
```

Without `BB_GENERATE_MIRROR_TARBALLS`, Git sources stay as clones in `DL_DIR/git2/`, and an HTTP mirror cannot serve them. With it, BitBake also writes one archive for each repository, `git2_<host>.<path>.tar.gz`.

Then test the mirror from an empty `DL_DIR`:

```bitbake
INHERIT += "own-mirrors"
SOURCE_MIRROR_URL = "https://mirror.example.com/yocto-sources"
BB_FETCH_PREMIRRORONLY = "1"
DL_DIR = "${TOPDIR}/downloads-test"
```

Run this test for each release, not once. A new recipe is only in the mirror if somebody ran the first build again.

`AUTOREV` cannot work offline, and neither can a tag or branch name in `SRCREV`. The `archiver` class can also fill a mirror from a build, which helps with license obligations. [Chapter 32](../part-08-security-compliance/32-license-compliance.md) covers it.

## 8.6 `externalsrc`, and its effect on reproducibility

During development, it is useful to compile a working copy on your disk. The `externalsrc` class replaces the sources of a recipe with a folder:

```bitbake
# conf/local.conf
INHERIT += "externalsrc"
EXTERNALSRC:pn-sensord = "/home/dev/src/sensord"

# Only if the project cannot build outside its source folder:
# EXTERNALSRC_BUILD:pn-sensord = "/home/dev/src/sensord"
```

The class changes the recipe in several ways:

| Change | Consequence |
|---|---|
| `S` points to your folder | You edit the files directly, and BitBake compiles them as they are |
| `do_fetch`, `do_unpack`, and `do_patch` are removed | The patches of the recipe are **not** applied |
| `do_compile` depends on a hash of the folder | Changes trigger a rebuild, committed or not |
| The recipe does not write shared state | Your colleagues do not receive your local changes |
| The recipe is not in the parse cache | Each start of BitBake parses it |

BitBake prints a note when it compiles such a recipe, `compiling from external source tree`. The build is **not reproducible**: `SRCREV`, the version, and the SBOM describe the recipe, but the binary comes from the state of a folder on one machine.

`devtool modify` (Chapter 15) uses this class, and also creates the Git repository with the patches applied. Prefer it to a manual configuration. In CI, reject a build that uses the class. For example, in a class for release builds:

```bitbake
python () {
    if d.getVar("EXTERNALSRC"):
        bb.fatal("%s uses an external source tree" % d.getVar("PN"))
}
```

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `Checksum mismatch!` | Error page, or an archive generated again | Open the `_bad-checksum_` file and compare it with the official release |
| `does not set any branch parameter` | `branch` is missing in a Git URL | Add `branch=`, or `nobranch=1` |
| Git revision not found in the branch | Force push, wrong branch, or a commit only on a tag | Correct `branch`, or use `nobranch=1` |
| Private Git source works in a shell, but fails in CI | No SSH agent, or no `~/.netrc` for the CI user | Configure the CI user, not the recipe |
| The offline build fails only for Git sources | No mirror archives | Set `BB_GENERATE_MIRROR_TARBALLS` and fill the mirror again |
| The patches of a recipe have no effect | `externalsrc` is active | `devtool status`, then `devtool reset` |

## Summary

- The scheme of a URL selects the fetcher. Each HTTP download needs a SHA-256 checksum, and each Git source needs a full commit hash.
- BitBake tries `DL_DIR`, `PREMIRRORS`, upstream, and `MIRRORS`, in this order.
- `tag=` checks that the version and the commit agree. `AUTOREV` is for development only.
- Credentials belong on the host, never in metadata.
- Test your source mirror with `BB_FETCH_PREMIRRORONLY` and an empty `DL_DIR`.
- `externalsrc` trades reproducibility for speed. Keep it out of CI.

## Review questions

1. A download fails with a checksum mismatch. Why is it wrong to copy the new value into the recipe at once?
2. What is the difference between `PREMIRRORS` and `MIRRORS`, and which one protects you when an upstream site disappears?
3. Why should `SRCREV` contain a commit hash and not a tag name, and what does `tag=` add?
4. Where does a password in `SRC_URI` end up? Name three places.
5. How do you prove that your mirror holds all the sources of an image?
6. A colleague's image has a fix that is not in any repository. Which class explains this, and how do you find it?
