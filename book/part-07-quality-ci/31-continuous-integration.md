# Chapter 31. Continuous integration

A Yocto pipeline handles a very large build that seldom changes much. Its speed depends almost entirely on the shared caches, and its trustworthiness depends on who may write to them. This chapter designs the pipeline, the caches, and the runners, and then puts them together in two example configurations.

## Objectives

After this chapter, you can:

- Divide a pipeline into stages with a clear purpose and a clear failure.
- Share downloads, sstate, and hash equivalence without giving write access to unreviewed code.
- Size runners, and decide what they keep between jobs.
- Rebuild a release that is several years old.
- Write a pipeline for GitLab CI or GitHub Actions that contains almost no build logic.

## 31.1 Pipeline stages: parse check, build, test, sign, and publish

| Stage | Command | Finds | Typical duration |
|---|---|---|---|
| Parse check | `bitbake --parse-only` | Syntax errors, missing layers, append files without a recipe | Minutes |
| Build | `bitbake <image>` | Compile, packaging, and QA errors | Minutes with a warm cache, hours without |
| Test | `bitbake -c testimage <image>` | Images that do not boot, services that do not start | Minutes |
| Sign | A separate service | Nothing: it gives the release its authority | Seconds |
| Publish | Copy with checksums | Nothing: it makes the result permanent | Minutes |

Some design rules:

- **Fail early.** The parse check runs first, on a small runner, and stops a wrong merge request before it uses a large one. Add `yocto-check-layer` here for layers that you publish ([Chapter 17](../part-04-layers-distro-machine-image/17-layer-design.md)).
- **One build for each configuration.** Splitting an image into several jobs by recipe brings nothing: BitBake already runs tasks in parallel, and each job would have to parse and restore the same objects. Use separate jobs for separate machines or distros only.
- **Keep the build and the test together.** On a runner that keeps nothing, a separate test job must transfer the image or restore it. A single job is simpler, and the test costs little beside it.
- **Sign outside the build.** A build job executes code from hundreds of sources. A job that holds the release key must execute none of it. The build uses development keys, and a separate job or a signing service with a hardware module signs the finished artifacts. [Chapter 36](../part-08-security-compliance/36-verified-boot.md) describes the keys.
- **Publish once.** An artifact with a version never changes afterwards. Publish the image, the manifest, the SBOM, the debug file system, and the exact revisions of all layers together.

> **Note:** Fuller checks, such as a build without shared state, `oe-selftest`, and CVE reports, belong in a nightly or weekly pipeline. A build from nothing once a week is the only proof that you can still do it: with a warm cache, a source that has disappeared from its server goes unnoticed for months.

## 31.2 Shared caches: writers, readers, and trust boundaries

Three services make a pipeline fast. [Chapter 9](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md) explains how each of them works.

| Service | Content | Loss of the data costs |
|---|---|---|
| Download mirror (`DL_DIR`) | Source archives and Git mirrors | Possibly the ability to rebuild a release: back it up |
| Shared state (`SSTATE_DIR`) | Task outputs, by hash | Time only |
| Hash equivalence server | Relation between task hashes and output hashes | Time only, but the sstate cache loses much of its value |

Keep the last two consistent. If you erase the database and keep the objects, many objects become unreachable, because their names contain hashes that only the old database gives.

```mermaid
flowchart TB
    subgraph U["Not trusted: read only"]
        DEV["Developer build"]
        MR["Runners for<br/>merge requests"]
    end
    subgraph C["Cache infrastructure"]
        PROXY["HTTPS proxy"]
        SS[("sstate and<br/>downloads")]
        HS["Hash equivalence<br/>server"]
    end
    subgraph P["Trusted: reviewed code only"]
        MAIN["Runners for<br/>protected branches"]
        SIGN["Signing service"]
    end
    REL[("Release storage")]
    DEV -->|"HTTPS GET, wss"| PROXY
    MR -->|"HTTPS GET, wss"| PROXY
    PROXY -->|read| SS
    PROXY -->|"read; write<br/>with a token"| HS
    MAIN -->|"mount, read and write"| SS
    MAIN -->|"wss, with a token"| PROXY
    MAIN -->|"unsigned artifacts"| SIGN
    SIGN --> REL
```

*Figure D31.1. CI infrastructure with sstate and hash equivalence servers.*

### The trust boundary

An sstate object is an archive that BitBake unpacks into the build. Its name is a hash of the **inputs** of the task, and nothing in it proves that the content is really the result of these inputs. Whoever can write to the cache can therefore put any binary into your next release, without a trace in Git.

A merge request contains code that nobody has reviewed yet, and a recipe can run any command. From this follows one rule: **only builds of reviewed code write to the shared cache.** The same is true for the hash equivalence server, because a false equivalence redirects a build to the wrong object.

| Role | Shared state | Hash equivalence | Source of its permission |
|---|---|---|---|
| Writer: protected branches | Direct access to the directory | `BB_HASHSERVE` is the team server, with a token | Runner reserved for protected branches |
| Reader: merge requests, developers | `SSTATE_MIRRORS` over HTTPS | `BB_HASHSERVE = "auto"`, team server as upstream | None needed |

```bitbake
# ci/writer.conf
DL_DIR = "/srv/cache/downloads"
SSTATE_DIR = "/srv/cache/sstate"
BB_GENERATE_MIRROR_TARBALLS = "1"
BB_HASHSERVE = "wss://hashserv.example.com"
```

```bitbake
# ci/reader.conf
SSTATE_MIRRORS = "file://.* https://cache.example.com/sstate/PATH;downloadfilename=PATH"
SOURCE_MIRROR_URL = "https://cache.example.com/downloads"
INHERIT += "own-mirrors"
BB_HASHSERVE = "auto"
BB_HASHSERVE_UPSTREAM = "wss://hashserv.example.com"
```

> **Warning:** `BB_HASHSERVE_UPSTREAM` is for lookups only. The local server queries the upstream server, but never sends new equivalences to it. If the writers use this setting too, the team server stays empty, and nobody notices anything except poor reuse. Writers must set `BB_HASHSERVE` to the team server itself.

Start the server with minimal rights for anonymous clients. Without this option, everybody may also report equivalences and administer the database:

```bash
# On the cache server, behind a proxy that adds TLS
bitbake-hashserv --bind ws://127.0.0.1:8686 \
    --database /srv/hashserv/hashserv.db --anon-perms @read
```

The writers log in with a user and a token. BitBake reads them from `BB_HASHSERVE_USERNAME` and `BB_HASHSERVE_PASSWORD`, or from an entry in `~/.netrc` whose machine name is the complete value of `BB_HASHSERVE`.

Signatures on shared state add a second barrier for storage that you do not fully control. `SSTATE_SIG_KEY` signs each object with GPG, and `SSTATE_VERIFY_SIG = "1"` rejects objects without a valid signature. The key is then on every writer, so this protects against a compromised storage and not against a compromised writer.

### Maintenance

The cache grows without limit. Remove what no build uses any more, for example objects not accessed for a month, and remove the unused entries of the hash equivalence database at the same time. If the file system is mounted with `noatime`, the access time is not usable. BitBake updates the modification time of objects that it uses if it has write access, so readers over HTTP do not count.

## 31.3 Runner sizing, ephemeral runners, and storage

There is no universal size, but the proportions are stable:

- **Memory limits the parallelism.** Large C++ and Rust projects can need more than 2 GB per compiler process. A machine with many cores and little memory swaps or kills the compiler. Limit it with `BB_NUMBER_THREADS` and `PARALLEL_MAKE`.
- **The storage must be local and fast.** `TMPDIR` holds millions of small files. Put it on a local SSD, never on NFS: BitBake refuses this location. The sstate directory has fewer and larger files, and is often shared over NFS.
- **Disk space.** Plan 100 GB or more for a build without shared state of a medium image. `INHERIT += "rm_work"` reduces this strongly. `BB_DISKMON_DIRS` stops a build before the disk is full.

One large runner beats several small ones for a single image, because the critical path runs at the speed of one core and the rest benefits from all of them. Several runners help when several merge requests wait.

When two builds share one machine, both assume that they own it. BitBake can wait before it starts new tasks while the machine is under pressure:

```bitbake
# In the configuration of the runners: values to calibrate on your machine
BB_PRESSURE_MAX_CPU = "15000"
BB_PRESSURE_MAX_IO = "15000"
```

### Ephemeral or persistent

An **ephemeral** runner starts from a clean image for each job, and disappears afterwards. This has two benefits: no job can leave something behind for the next one, and every build proves that the cache and the pinned revisions are sufficient. The price is the parse and the restoration of the sstate objects at each start, a few minutes.

A **persistent** runner with its old `tmp/` starts faster. It also hides errors: undeclared dependencies, files from an earlier configuration, and a disk that fills up. For merge requests there is a security reason too: an unreviewed job can modify what the next job uses.

Use ephemeral runners, and invest the saved maintenance in the caches. The parse cache of BitBake is not worth saving: it is rebuilt in minutes.

> **Warning:** Do not give a runner the Docker socket of its host or privileged containers to make `testimage` work. Both are equivalent to root on the machine. QEMU needs only `/dev/kvm`, and only when the target has the architecture of the host. For all the rest, use `slirp`.

## 31.4 Pinned manifests, release branches, and rebuilding a past release

A pipeline must build a **defined** state of all layers. A configuration that follows branches builds something else each day, and a red pipeline no longer tells you whose change caused it.

Pin every layer to a commit, in a file of your main repository. `bitbake-setup` reads such a file ([Chapter 3](../part-01-foundations/03-host-setup-first-build.md)):

```json
"openembedded-core": {
    "git-remote": {
        "uri": "https://git.openembedded.org/openembedded-core",
        "branch": "wrynose",
        "rev": "16a03ed6c2db2fa1d7edac4f288a74958a00eb9f"
    }
}
```

An update of OE-Core is then a merge request like any other: one line changes, the pipeline builds and tests it, and the history shows when it arrived. Let a scheduled job open this merge request each week. `kas` lock files and `repo` manifests with fixed revisions serve the same purpose.

`bitbake-setup` also writes `config/sources-fixed-revisions.json` in its setup directory, with the revisions that it has really checked out. Publish this file with each release.

**Release branches.** Create a branch in your layers when a product version enters maintenance, such as `release/3.2`. Its pin file follows the stable branch of the LTS and takes security fixes only. Give each release branch the same pipeline and the same caches: the hashes keep the objects apart.

**Rebuild of a past release.** You will need it when a customer has a problem with a version from three years ago. It takes more than the metadata:

| Needed | Where it comes from |
|---|---|
| Exact revisions of all layers | The file published with the release |
| All sources | Archived `DL_DIR`, with `BB_GENERATE_MIRROR_TARBALLS = "1"` for the Git repositories |
| The build host | Archived container image, referenced by digest and not by tag |
| The configuration | In Git: nothing set by hand in the CI system |
| Signing keys and certificates | Key management, with a plan for expired certificates |

Test it with the network closed: `BB_NO_NETWORK = "1"`, an empty sstate directory, and the archived download directory. Do this **at release time**, when a missing source can still be found.

## 31.5 Example pipelines for GitLab CI and GitHub Actions with self-hosted runners

```mermaid
sequenceDiagram
    actor D as Developer
    participant F as GitLab or GitHub
    participant R as Reader runner
    participant C as Cache servers
    participant W as Writer runner
    D->>F: Open a merge request
    F->>R: Job: parse
    R-->>F: Passed
    F->>R: Job: build and test
    R->>C: Read hashes and objects
    C-->>R: Most tasks restored
    R->>R: Build the rest, testimage
    R-->>F: Passed, JUnit report
    Note over R: Runner destroyed,<br/>nothing written to the cache
    D->>F: Review, merge
    F->>W: Job on the main branch
    W->>C: Read
    W->>W: Build the rest, testimage
    W->>C: Write new objects and equivalences
    W-->>F: Passed
```

*Figure D31.2. Pipeline of a merge request.*

The work of a merge request is done twice: once by the reader, and once by the writer after the merge. This is the price of the trust boundary. It is small, because only the changed recipes are affected.

The two examples in [Lab 14](../../labs/lab-14-ci-cache/README.md) have the same structure. All build logic is in one script, `ci/run.sh`, which works on a developer's machine as well. The YAML files only decide **where** each stage runs, and with which role:

```yaml
# .gitlab-ci.yml, excerpt
build:merge-request:
  extends: .build
  tags: [yocto-reader]
  variables:
    CI_ROLE: reader
  rules:
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"

build:main:
  extends: .build
  tags: [yocto-writer]
  interruptible: false
  variables:
    CI_ROLE: writer
  rules:
    - if: $CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH
```

```yaml
# .github/workflows/build.yml, excerpt
  build:
    needs: parse
    runs-on: [self-hosted, "${{ github.event_name == 'pull_request' && 'yocto-reader' || 'yocto-writer' }}"]
    env:
      CI_ROLE: ${{ github.event_name == 'pull_request' && 'reader' || 'writer' }}
```

`CI_ROLE` selects a configuration file. It is **not** the protection: a merge request can change the script, the YAML file, and the variable. The protection is what the runner can reach, and which jobs the runner accepts:

| | GitLab CI | GitHub Actions |
|---|---|---|
| Reserve the writers | Mark the runner as **protected**: it accepts only jobs from protected branches and tags | Put the runners in a **runner group**, limited to selected repositories and to this workflow on the main branch |
| Hide the token | **Protected** variable, of type file | Secret of an **environment** limited to the main branch |
| Ephemeral runner | Docker or autoscaling executor, one container per job | `config.sh --ephemeral` |
| Test report | `artifacts:reports:junit` | Upload as an artifact |

The volume `/srv/cache` is mounted on the writers only. A reader that asks for the writer configuration fails, because the directory does not exist there.

> **Warning:** GitHub advises against self-hosted runners for public repositories, because a pull request from a fork can run code on your machine. Hosted runners are possible for the parse check. For complete builds, their disk is usually too small.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| The second pipeline rebuilds everything | Runners write to a local `SSTATE_DIR`, or a variable such as a build number enters the signatures | Read the `Sstate summary` line, then compare signatures ([Chapter 9](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md)) |
| Good reuse on the writers, poor reuse on the readers | The writers do not report equivalences to the team server | Set `BB_HASHSERVE` to the server on the writers |
| Mirrors show 0 in the summary | Wrong path in `SSTATE_MIRRORS`, or a certificate error | Request one object with `curl` from the runner |
| The compiler is killed at random | Not enough memory for the parallelism | Reduce `PARALLEL_MAKE` and `BB_NUMBER_THREADS` |
| An old release does not build: a source is missing | The server has removed it, and it was never archived | Restore `DL_DIR` from the backup; test offline at release time |
| Two jobs on one runner fail with a lock error | Both use the same build directory | One directory per job, or one job per runner |

## Summary

- Order the stages by cost: parse, build and test, then sign and publish in a trusted environment.
- Downloads, shared state, and hash equivalence belong together. Only reviewed code writes to them.
- Readers use the team server as upstream. Writers must use it directly.
- Ephemeral runners with good caches are simpler and safer than persistent ones.
- Pin all layers, publish the revisions with the release, and test the offline rebuild on the release day.
- Keep the logic in a script, and enforce the roles through the runners.

Practice with [Lab 14](../../labs/lab-14-ci-cache/README.md).

## Review questions

1. A colleague suggests that merge requests write to the shared cache, to save the second build. Which attack does this allow?
2. All your machines use `BB_HASHSERVE = "auto"` and `BB_HASHSERVE_UPSTREAM`. The upstream database stays empty. Why?
3. Why is `CI_ROLE=reader` in the pipeline file not a security measure?
4. Which data of the CI infrastructure must be in the backup, and which can be lost?
5. Name three things besides the Git revisions that you need to rebuild a release after four years.
6. Why does the signing stage not run in the build job?
