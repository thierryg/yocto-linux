# Part VII: Quality, test, and CI

Prove that the build is correct, and prove it again for every change

## Agenda

| Chapter | Subject | Lab |
|---|---|---|
| 29 | Build quality | |
| 30 | Automated testing | Lab 13 |
| 31 | Continuous integration | Lab 14 |

> **Trainer:** Ask how long the build of a merge request takes in each company, and what is tested automatically after it. Write the numbers on the board for the discussion of the shared cache.

## The QA checks of OE-Core

```text
QA Issue: File /usr/bin/app in package app
  contains reference to TMPDIR [buildpaths]
```

| Variable | Effect |
|---|---|
| `ERROR_QA` | The task fails |
| `WARN_QA` | A warning |
| Neither | A note in the log |

In 6.0, almost all checks are errors. In 5.0, many were warnings.

## `INSANE_SKIP` discipline

```bitbake
# Vendor library, delivered without debug information.
# Ticket ACME-1042. Review at the next SDK.
INSANE_SKIP:${PN} += "already-stripped"
```

- Know the cause, not only the message
- One check, one package
- A reason and a review date
- Prebuilt binaries: often legitimate. Your own code: almost never

> **Trainer:** Ask participants to search for INSANE_SKIP in their own layers during the break, and to count how many have a comment.

## Triage of a QA failure

{{diagram D29.1}}

## `buildhistory`: what changed

```bash
INHERIT += "buildhistory"     # in local.conf
buildhistory-diff             # last build against the one before
```

- Files, dependencies, and sizes of packages and images
- Attach the difference to merge requests that update recipes
- Set a limit for `IMAGESIZE`
- Keep the repository between CI builds

## Reproducible builds

| Cause of a difference | Answer |
|---|---|
| Date and time | `SOURCE_DATE_EPOCH` |
| Build path | `-ffile-prefix-map` |
| User and host name | Fixed values, `pseudo` |
| Order of files | Sorted lists |

```bash
oe-selftest -r reproducible.ReproducibleTests.test_reproducible_builds
```

> **Trainer:** Connect this to Chapter 9. Hash equivalence compares outputs, so a recipe that is not reproducible starts a rebuild wave every time.

## `buildstats`: where the time goes

- `buildstats-summary`: longest tasks
- `buildstats-diff`: CPU time between two builds
- `pybootchartgui`: tasks on a time axis

Long periods with **one** running task are the critical path. More cores do not help there.

## Four test tools, one framework

| Tool | Tests | Runs on |
|---|---|---|
| `ptest` | A component | Target |
| `testimage` | A booted image | Host, over SSH |
| `testsdk` | An SDK | Host |
| `oe-selftest` | Recipes, classes, tools | Host |

## `ptest`

```bash
#!/bin/sh
for t in tests/test-*; do
    if "$t" >"$t.log" 2>&1; then
        echo "PASS: $(basename "$t")"
    else
        echo "FAIL: $(basename "$t")"
    fi
done
```

- The recipe inherits `ptest` and installs `run-ptest`.
- `bitbake -c testimage core-image-ptest-zlib` tests one recipe.
- Run the tests of what you patch or upgrade.

## `testimage`

```bitbake
IMAGE_CLASSES += "testimage"
TEST_SUITES = "ping ssh training_hello"
TEST_RUNQEMUPARAMS = "slirp"
```

```bash
bitbake training-image
bitbake -c testimage training-image
```

- The task tests the last image: always build first.
- `slirp`: no root rights, works in a container.
- The tested image has an empty root password. Do not ship it.

> **Trainer:** Show a run live and open testresults.json afterwards. Ask what differs between the test image and the product image, and how to keep this difference small.

## A test case

```python
class GatewayTest(OERuntimeTestCase):

    @OETestDepends(['ssh.SSHTest.test_ssh'])
    @OERequirePackage(['acme-gateway'])
    def test_service_is_active(self):
        status, output = self.target.run(
            'systemctl is-active acme-gateway')
        self.assertEqual(status, 0, msg=output)
```

- In any layer: `lib/oeqa/runtime/cases/<module>.py`
- `OERequirePackage` fails, `OEHasPackage` only skips.

> **Trainer:** A skipped test looks like a success in most dashboards. Ask which decorator belongs in a product test, and why.

## Real hardware

| | labgrid | LAVA |
|---|---|---|
| Form | Python library and client | Server with a job queue |
| Unit | A reserved place | A YAML job |
| Fits | Small and medium labs | Many boards, large campaigns |

- `TEST_TARGET = "simpleremote"` does not install the image.
- A target class in your layer connects `testimage` to the lab.

## What runs when

| Trigger | Tests |
|---|---|
| Merge request | QEMU, short suite |
| Main branch or night | One board of each type |
| Weekly | Build without shared state |
| Release candidate | Power cuts, long runs, several boards |

## Lab 13. Automated image test

- Enable `testimage` for `training-image`.
- Write three tests for `training-hello`.
- Remove the program from the image, and see what each decorator reports.

**Result:** custom OEQA test passes in `testimage`.

> **Trainer:** Allow 60 minutes. The boot without KVM takes about a minute or more, so ask participants to write the whole test before the first run.

## Pipeline stages

| Stage | Finds |
|---|---|
| Parse check | Syntax, missing layers |
| Build | Compile and QA errors |
| Test | Images that do not boot |
| Sign | Runs in a separate, trusted job |
| Publish | Image, SBOM, symbols, revisions |

The job that holds the release key compiles nothing.

## Trust boundary of the cache

{{diagram D31.1}}

> **Trainer:** Ask what an attacker can do with write access to shared state. The name of an object is a hash of its inputs, so nothing shows that its content is wrong.

## Writers and readers

| | Writer | Reader |
|---|---|---|
| Who | Protected branches | Merge requests, developers |
| Shared state | `SSTATE_DIR` on the volume | `SSTATE_MIRRORS`, HTTPS |
| `BB_HASHSERVE` | The team server | `auto`, with the team server upstream |

An upstream server is only queried. If the writers use it too, the team server stays empty.

## Runners

- Local SSD for `TMPDIR`, never NFS
- About 2 GB of memory for each compiler process, or less parallelism
- One large runner beats several small ones for one image
- Ephemeral: every build proves that the pins and the cache are sufficient
- No Docker socket, no privileged containers

## Rebuild an old release

| Needed | Source |
|---|---|
| Revisions of all layers | Published with the release |
| Sources | Archived `DL_DIR`, mirror tarballs |
| Build host | Container image, by digest |
| Keys | Key management |

Test it with `BB_NO_NETWORK = "1"` on the day of the release.

> **Trainer:** Ask who could rebuild the version that their oldest customer runs. The honest answers make the point better than the slide.

## Pipeline of a merge request

1. **Reader** runs the parse check.
2. **Reader** restores most tasks, builds the rest, and runs `testimage`.
3. The runner is destroyed. It wrote nothing to the cache.
4. Review and merge.
5. **Writer** builds and tests the main branch, and fills the cache.

The changed recipes are built twice. This is the price of the trust boundary.

## Protection is in the runner

A merge request can change the YAML file, the script, and `CI_ROLE`.

| | GitLab | GitHub |
|---|---|---|
| Writers | Protected runner | Runner group for the workflow on `main` |
| Token | Protected variable | Environment secret |
| Ephemeral | One container per job | `--ephemeral` |

Keep the build logic in one script that also runs on a workstation.

## Lab 14. CI pipeline with shared cache

- Simulate two writers and one reader on your machine.
- Read `Local`, `Mirrors`, and `Missed` for each run.
- Break the cache with a build number.
- Write the pipeline files and the two roles.

**Result:** second run restores tasks from sstate.

> **Trainer:** Allow 75 minutes. Groups without a CI server can stop after the script works locally, and compare their YAML file with the solution.

## Recap

- Exceptions to QA checks need a reason and a review date.
- `buildhistory` shows what a change does to the image.
- A product test fails when its package is missing.
- Only reviewed code writes to the shared cache.
- Writers use the hash server directly, readers through `auto`.
- Rebuild the release offline on the day you publish it.
