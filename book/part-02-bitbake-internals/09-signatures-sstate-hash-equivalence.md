# Chapter 9. Signatures, shared state, and hash equivalence

BitBake decides what to run by comparing signatures, not timestamps. This chapter explains how a signature is computed, how shared state reuses past work, and how hash equivalence stops a rebuild that changes nothing.

## Objectives

After this chapter, you can:

- Name the three hashes of a task and say what each one is for.
- Predict which tasks run again after a change.
- Share a cache between developers and CI without trusting the wrong writers.
- Find the variable that causes an unexpected rebuild.

## 9.1 Base hash, task hash, and unified hash

BitBake computes three hashes for each task:

| Hash | Computed from | When |
|---|---|---|
| Base hash | The task code and the variables it uses | At parse time |
| Task hash | The base hash, the checksums of local files, and the unified hashes of the tasks it depends on | When the run queue is built |
| Unified hash | The task hash by default, or an equivalent hash supplied by the hash equivalence server | Before the task is looked up or run, and again after it runs |

The unified hash names the stamp file and the shared state object. A task whose unified hash already has a stamp in `tmp/stamps/` does not run.

The base hash uses the **unexpanded** value of variables together with the values of the variables they reference. For `B = "${A}-x"`, the signature contains `${A}-x` and also the value of `A`. BitBake finds the references by parsing shell and Python code, so a variable read through a computed name escapes it. Declare such a variable explicitly:

```bitbake
# The name is computed at run time: BitBake cannot see the dependency.
python do_report() {
    for name in ("VENDOR", "PRODUCT"):
        bb.plain(d.getVar("ACME_" + name) or "")
}
do_report[vardeps] += "ACME_VENDOR ACME_PRODUCT"
addtask report
```

The code that computes signatures is a class chosen by `BB_SIGNATURE_HANDLER`. OE-Core 6.0 uses `OEEquivHash`.

```mermaid
classDiagram
    class SignatureGenerator {
        +finalise(fn, d, variant)
        +prep_taskhash(tid, deps, caches)
        +get_taskhash(tid, deps, caches)
        +get_unihash(tid)
    }
    class SignatureGeneratorBasic {
        +basehash
        +taskhash
        +dump_sigtask(mcfn, task, stampbase, runtime)
    }
    class SignatureGeneratorBasicHash {
        +stampfile(stampbase, mcfn, taskname, extrainfo)
        +invalidate_task(task, mcfn)
    }
    class SignatureGeneratorUniHashMixIn {
        +server
        +method
        +get_unihashes(tids)
        +report_unihash(path, task, d)
    }
    class SignatureGeneratorOEBasicHashMixIn {
        +rundep_check(...)
        +checkhashes(sq_data, missed, found, d)
        +dump_lockedsigs(sigfile, taskfilter)
    }
    class SignatureGeneratorOEEquivHash {
        name = OEEquivHash
    }
    SignatureGenerator <|-- SignatureGeneratorBasic
    SignatureGeneratorBasic <|-- SignatureGeneratorBasicHash
    SignatureGeneratorBasicHash <|-- SignatureGeneratorOEEquivHash
    SignatureGeneratorUniHashMixIn <|-- SignatureGeneratorOEEquivHash
    SignatureGeneratorOEBasicHashMixIn <|-- SignatureGeneratorOEEquivHash
```

*Figure D9.1. Signature generator classes in BitBake and OE-Core.*

## 9.2 What enters a signature, and how to exclude variables correctly

These inputs change a signature:

- The body of the task, including `:append` and `:prepend` additions
- Every variable the task references, directly or not
- The variables added with `[vardeps]`, and the task flags that change the execution, such as `[cleandirs]` and `[dirs]`. `BB_SIGNATURE_EXCLUDE_FLAGS` lists the flags that do not count, such as `[doc]` and `[depends]`
- The content of local files listed in `SRC_URI` with `file://`
- The unified hashes of the tasks it depends on

A comment outside a function body or a recipe rename in a different layer does not.

Some variables differ from host to host and never affect the output: `TMPDIR`, `DL_DIR`, or `SSTATE_DIR`. `bitbake.conf` lists them in `BB_BASEHASH_IGNORE_VARS`. To exclude a variable of your own, choose the narrowest tool:

| Mechanism | Scope | Use it when |
|---|---|---|
| `do_task[vardepsexclude] += "VAR"` | One task | The task reads the variable, but its output does not depend on it |
| `VAR[vardepvalue] = "..."` | One variable | A stable value should stand in for the real one |
| `BB_BASEHASH_IGNORE_VARS` | Whole build | The variable is purely local to the host |

> **Warning:** An exclusion is a promise that the output does not change. If it does change, shared state serves stale objects, and nothing reports an error. When a build ID must appear on the target, write it at image level (`image-buildinfo`) instead of hiding it from a compile task.

Never put `DATETIME` or a similar moving value in a variable that a task uses. The value differs between the parse in the server and the parse in the worker, and BitBake reports the error `the basehash value changed from ... to ...`. The tasks still run, but the command returns a failure. The metadata is then said to be non-deterministic.

## 9.3 Shared state objects, setscene tasks, and relocation

Shared state (sstate) stores the output of some tasks in `SSTATE_DIR`. Each object is a `.tar.zst` archive with a `.siginfo` file that records every input of the signature. The file name carries the recipe, architecture, version, unified hash, and task.

Only tasks listed in `SSTATETASKS` produce objects. The main ones are:

| Task | Content of the object |
|---|---|
| `do_populate_sysroot` | Headers, libraries, and tools that other recipes use |
| `do_packagedata` | Runtime metadata of the packages |
| `do_package` | Split package trees |
| `do_package_write_rpm`, `_ipk`, `_deb` | Final package files |
| `do_deploy` | Kernel, bootloader, and other deployed files |
| `do_populate_lic` | License texts |

For each of these tasks, BitBake defines a **setscene** variant, such as `do_populate_sysroot_setscene`, that unpacks the object instead of running the task. `do_compile` and `do_install` have no object. When all the outputs of a recipe come from sstate, BitBake skips them completely.

An object can contain absolute paths. Before the archive is written, the class replaces the known prefixes of text files with placeholders and records the affected files in `fixmepath`. The setscene task puts the local paths back. Native binaries need two more steps. The `chrpath` class makes their `RPATH` relative, so that they find their libraries in the new location. Their dynamic loader is the subject of Section 9.5.

## 9.4 Hash equivalence: `BB_HASHSERVE`, output hashes, and early cutoff

Input hashes alone are pessimistic. If you add a comment to a C file in `zlib`, the task hash of `zlib:do_compile` changes, and so do the task hashes of everything that depends on it, even though the binary is the same.

Hash equivalence adds a check on the **output**. After a task with an sstate object runs, `OEOuthashBasic()` hashes the names, permissions, and content of the files it produced. The worker sends the task hash and the output hash to the server. If the server already knows this output for the same method, it returns the unified hash of the first task that produced it. The dependents then compute their task hashes from an unchanged unified hash and find their existing objects.

The comparison is made for each task, not for the whole recipe. A comment at the end of a C file leaves the libraries identical, so `do_populate_sysroot` keeps its unified hash and no dependent compiles again. The `-src` package contains the C file itself, so the output of `do_package` does change. The dependents therefore run `do_package`, `do_package_write_*`, and the SPDX tasks again. These tasks take seconds. The compilation that is avoided can take hours.

![Without hash equivalence, a comment in zlib recompiles all dependents. With it, only zlib is compiled](../../illustrations/i9.1-rebuild-wave.svg)

*Figure I9.1. A rebuild wave stopped by hash equivalence.*

```mermaid
sequenceDiagram
    participant R as RunQueue
    participant H as Hash equivalence server
    participant S as Shared state cache
    participant W as Worker
    R->>H: Unified hash for this task hash?
    H-->>R: Unified hash, or nothing
    Note over R,H: No answer: unified hash = task hash
    R->>S: Object with this unified hash?
    alt Object found
        S-->>R: Yes
        R->>W: Run do_x_setscene
        W->>S: Fetch and unpack the object
    else Object missing
        S-->>R: No
        R->>W: Run do_x and what it needs
        W->>S: Store the object
        W->>H: Report task hash and output hash
        H-->>W: Unified hash to use from now on
        W-->>R: Unified hash changed
        Note over R,H: Recompute the hashes of dependents and check shared state again
    end
```

*Figure D9.2. Setscene lookup with a hash equivalence server.*

OE-Core sets `BB_HASHSERVE = "auto"`, which starts a private server for each build directory. A private server only knows local history. For a team, run one server next to the sstate cache:

```bash
# On the cache host
bitbake-hashserv --bind ws://:8686 --database /srv/hashserv/hashserv.db \
    --anon-perms @read,@report
```

```bitbake
# conf/site.conf of a machine that fills the shared cache
BB_HASHSERVE = "ws://cache.example.com:8686"

# conf/site.conf of a machine that only reads it
BB_HASHSERVE = "auto"
BB_HASHSERVE_UPSTREAM = "ws://cache.example.com:8686"
```

The two roles need different settings. An upstream server is only queried: the local server never sends new equivalences to it. If all machines use `BB_HASHSERVE_UPSTREAM`, the team server stays empty.

By default, the server also gives anonymous clients the permission `@db-admin`, which lets them delete entries. The option `--anon-perms` above removes it, but anyone who can reach the port can still report equivalences. Use this setup only on a trusted network. [Section 31.2](../part-07-quality-ci/31-continuous-integration.md#312-shared-caches-writers-readers-and-trust-boundaries) describes a server with accounts.

> **Warning:** Share the cache and the hash equivalence server together. An sstate mirror without the matching server gives a poor hit rate, because objects are named after unified hashes that the client cannot look up.

## 9.5 `uninative` and sharing native artifacts across host distributions

A native tool built on Fedora links to Fedora's C library and may need symbols that Ubuntu does not have. Without help, native objects would only be valid on one host distribution.

`uninative` solves this with a prebuilt C library and loader that OE-Core downloads. Native binaries are patched to use this loader, so an object built on one host runs on any other. The `uninative` tarball must therefore contain a glibc at least as recent as the one on the newest build host.

When a new host distribution ships a newer glibc, `uninative` is disabled with a warning, and native objects move to a namespace that is specific to the distribution. The symptom is a sudden loss of cache hits on `-native` recipes. The fix is to update OE-Core to a point release that has a newer `uninative`.

## 9.6 Sharing sstate through NFS, HTTP mirrors, and CDNs

| Method | Configuration | Fits |
|---|---|---|
| NFS | `SSTATE_DIR` on a common mount | A few trusted builders on a fast LAN |
| HTTP mirror | `SSTATE_MIRRORS` | Developers who read a cache written by CI |
| CDN or object store | `SSTATE_MIRRORS` with an HTTPS or `s3://` URL | Several sites, cloud runners |

A read-only mirror:

```bitbake
SSTATE_MIRRORS ?= "file://.* https://cache.example.com/sstate/PATH;downloadfilename=PATH"
```

BitBake replaces `PATH` with the relative path of the object. The Yocto Project publishes a public cache for its own releases. OE-Core provides a fragment that configures both the mirror and the matching hash server:

```bash
# In the build directory
bitbake-config-build enable-fragment core/yocto/sstate-mirror-cdn
```

Whoever can write to the cache can put code in the product. Give write access to CI only, on protected branches, and let developers read. OE-Core can sign objects with GnuPG (`SSTATE_SIG_KEY`) and check them (`SSTATE_VERIFY_SIG = "1"`) when the storage itself is not trusted. [Chapter 31](../part-07-quality-ci/31-continuous-integration.md) covers the CI side.

## 9.7 Diagnosis of unexpected rebuilds with `bitbake-diffsigs`, `bitbake-dumpsig`, and `-S printdiff`

Start with a question: which task ran first, and what changed in its signature? Dependents are only victims.

```bash
# Compare the two most recent signatures of one task
bitbake-diffsigs -t training-hello do_compile

# Compare the current metadata with the closest object in shared state
bitbake -S printdiff training-image

# Print everything recorded in one signature
bitbake-dumpsig -t training-hello do_compile
```

`bitbake-diffsigs` names the cause directly:

```text
basehash changed from 6f1c... to a94e...
Variable TRAINING_BUILD_ID value changed from 'ci-1041' to 'ci-1042'
```

If the output says instead that the hash of a dependent task changed, follow that task. The command recurses through dependencies when it finds their signature files.

```mermaid
flowchart TD
    A["A task ran again"] --> B["bitbake-diffsigs -t recipe task"]
    B --> C{{"What changed?"}}
    C -->|"Hash of a dependency"| D["Repeat with that task"]
    D --> B
    C -->|"File checksum"| E["Expected if you edited the file.<br/>Otherwise look for a generated file<br/>in SRC_URI"]
    C -->|"Variable value"| F{{"Does it change<br/>the output?"}}
    F -->|Yes| G["The rebuild is correct.<br/>Move the variable to a later task"]
    F -->|No| H["Exclude it with vardepsexclude<br/>or vardepvalue"]
    C -->|"Task code"| I["Look for a bbappend, a class,<br/>or an override that differs"]
    C -->|"Nothing: same signature"| J["Missing object: check the mirror,<br/>the hash server, and pruning"]
```

*Figure D9.3. Finding out why a task was rebuilt.*

## 9.8 Cache pruning and sizing

Shared state only grows. Nothing removes old objects, and each change to a low-level recipe such as `glibc` adds a full set of new ones. Expect tens of gigabytes per release branch and machine, then watch the real growth.

Two ways to prune:

- **By use.** BitBake updates the modification time of the objects it uses, where it has write access. Delete what was not touched for a given period, for example `find /srv/sstate -type f -mtime +60 -delete`. This does not work with clients that only read over HTTP.
- **By reference.** `sstate-cache-management.py` in `openembedded-core/scripts/` keeps the objects used by the build directories you name, or the most recent object of each package.

```bash
# In openembedded-core/scripts: show what would be removed
./sstate-cache-management.py --cache-dir /srv/sstate --remove-duplicated --dry-run
```

Always start with `--dry-run`. Before you delete objects needed by a supported release, check that you can still rebuild that release from its sources: shared state is a cache, not an archive.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| Everything rebuilds on each CI run | `SSTATE_DIR` is not persistent, or a CI variable enters a signature | Check the "Sstate summary" line, then `bitbake-diffsigs` |
| `the basehash value changed` | Non-deterministic metadata, such as `DATETIME` or unordered Python sets | Sort the values, or remove the moving part |
| Good mirror, poor hit rate | The reader has no upstream hash server, or the writers do not report to it | Set `BB_HASHSERVE_UPSTREAM` on the readers and `BB_HASHSERVE` on the writers |
| Only `-native` recipes miss | `uninative` disabled on this host | Look for the warning at the start of the build, and update OE-Core |
| The target runs old code after a change | A variable was excluded although it changes the output | Remove the exclusion, and clean the recipe with `-c cleansstate` |

## Summary

- The base hash covers code and variables, the task hash adds files and dependencies, and the unified hash names the result.
- Setscene tasks restore outputs. Tasks without objects are skipped when their results are not needed.
- Hash equivalence compares the output of each task, so a change without effect on the binaries does not recompile the dependents.
- Share the sstate cache and the hash server together, and restrict who can write.
- To explain a rebuild, find the first task that changed and compare its signatures.

Practice with [Lab 4](../../labs/lab-04-unexpected-rebuild/README.md).

## Review questions

1. A developer adds a comment at the end of a C file in a library. Which tasks of the library run again, and why are its dependents not compiled again?
2. Why is it dangerous to add a variable to `vardepsexclude` when its value is compiled into a binary?
3. A new CI runner reads the team's sstate mirror but rebuilds most recipes. Name two causes and how to tell them apart.
4. Why does `do_compile` have no setscene variant?
5. What does `uninative` change in native binaries, and what goes wrong when it is too old for the host?
