# Lab 14. CI pipeline with shared cache

You simulate three CI runs on your machine and measure what the shared cache saves. Then you write the pipeline files for GitLab CI or GitHub Actions, with a strict separation between runners that write to the cache and runners that only read it.

| | |
|---|---|
| **Chapter** | [Chapter 31](../../book/part-07-quality-ci/31-continuous-integration.md) |
| **Machine** | `qemuarm64` |
| **Prerequisites** | [Lab 1](../lab-01-first-build/README.md) and [Lab 4](../lab-04-unexpected-rebuild/README.md). A CI server is optional |
| **Result** | Second run restores tasks from sstate |

`$LABS` is the path to the `labs/` folder of this course. Steps 1 and 2 run in the build directory, with the build environment loaded.

## Step 1. Simulate the runs

`simulate-ci.sh` starts a hash equivalence server and an HTTP server on `127.0.0.1`, then builds `training-hello` three times. A new compiler option represents the commit under test. Each run has a new build directory, which is deleted afterwards, as on an ephemeral runner:

| Run | Role | Shared state |
|---|---|---|
| 1 | Writer, first pipeline of the main branch | Direct access, empty |
| 2 | Writer, second pipeline, same commit | Direct access |
| 3 | Reader, merge request | Own empty directory, the shared cache over HTTP |

```bash
export LABS=/path/to/labs
bitbake-layers add-layer $LABS/meta-training      # if it is not there yet
$LABS/lab-14-ci-cache/simulate-ci.sh
```

Build `training-image` once in this build directory before you start. The script gives all runs read access to your existing `SSTATE_DIR`, so that they do not build the toolchain.

**Question 1.** Which part of the cost of a first run does this hide, and which option of the script measures the complete cost? Do not run it now: it takes hours and many gigabytes.

**Question 2.** Compare the columns `Local`, `Mirrors`, and `Missed` of the three runs. Why does run 3 use `Mirrors` where run 2 uses `Local`?

**Question 3.** Run 2 has nothing to compile, but it still takes time. What does BitBake do in this time?

## Step 2. Break the cache

Add a value that changes with each run to the signature of a task. In `simulate-ci.sh`, add this line in the function `run`, after the line that adds `CI_COMMIT`:

```bash
echo "CFLAGS:append:pn-training-hello = \" -DBUILD_ID=$1\"" >> "$dir/conf/local.conf"
```

Run the script again.

**Question 4.** Which recipes compile in runs 2 and 3 now? Name two values in a real CI system that cause the same effect.

Remove the line.

## Step 3. Write the two roles

Copy the starter files into a new directory, which represents your repository, next to a copy of the layer:

```bash
mkdir ~/product && cd ~/product && git init -b main
cp -r $LABS/lab-14-ci-cache/starter/ci .
cp -r $LABS/meta-training .
```

`ci/training.conf.json` pins the layers. Complete the other two files:

- `ci/writer.conf`: `DL_DIR` and `SSTATE_DIR` on the shared volume `/srv/cache`, new equivalences sent to the team server `wss://hashserv.example.com`.
- `ci/reader.conf`: the shared cache as an HTTPS mirror, the team server for lookups only.

**Question 5.** Why is `BB_HASHSERVE_UPSTREAM` wrong in `writer.conf`?

## Step 4. Write the pipeline

Write `ci/run.sh` with the stages `parse`, `build`, `test`, and `publish`. Then write `.gitlab-ci.yml` or `.github/workflows/build.yml` with these requirements:

1. A merge request runs `parse`, `build`, and `test` on a reader.
2. The main branch runs the same stages on a writer.
3. A tag also publishes the image, its manifest, and the exact revisions of the layers.
4. The token of the hash equivalence server is not available to a merge request.
5. The test results are visible in the web interface, or at least kept as an artifact.

**Question 6.** Somebody opens a merge request that changes `CI_ROLE` to `writer` and the runner label to `yocto-writer`. What stops this job? Where do you configure it?

The solution contains files for both systems. Try the script on your machine, without a CI server:

```bash
cd ~/product
git clone --branch yocto-6.0.5 --depth 1 https://git.openembedded.org/bitbake
CI_ROLE=reader ci/run.sh parse
```

The addresses under `example.com` do not exist. For a local test, delete the settings with these addresses from your copy of `ci/reader.conf`.

## Check your work

In the build directory of Step 1:

```bash
$LABS/lab-14-ci-cache/verify.sh
```

The script runs the simulation, and checks that runs 2 and 3 compile nothing.

## Clean up

```bash
rm -rf ci-sim ~/product
```

The simulation stops its two servers itself. The answers are in [solution/README.md](solution/README.md).
