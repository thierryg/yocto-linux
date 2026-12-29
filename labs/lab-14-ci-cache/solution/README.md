# Lab 14. Solution

| File | Purpose |
|---|---|
| [`ci/writer.conf`](ci/writer.conf), [`ci/reader.conf`](ci/reader.conf) | The two roles |
| [`ci/training.conf.json`](ci/training.conf.json) | Pinned layers for `bitbake-setup` |
| [`ci/testimage.conf`](ci/testimage.conf) | Test settings, added with `bitbake -R` |
| [`ci/run.sh`](ci/run.sh) | All the build logic |
| [`.gitlab-ci.yml`](.gitlab-ci.yml) | GitLab CI pipeline |
| [`.github/workflows/build.yml`](.github/workflows/build.yml) | GitHub Actions workflow |

In your repository, `ci/` and the pipeline file are at the top level, next to `meta-training/`.

## Answers

**Question 1.** The toolchain and all dependencies count as restored in run 1, because your build directory provides them. `Missed` therefore shows only the tasks that the commit changed. The option `-n` starts from nothing. The runs then use only the mirrors in your own `SSTATE_MIRRORS`, and build the rest from source, including the toolchain.

**Question 2.** Run 1 stores its objects in the shared directory. Run 2 uses the same directory as its own `SSTATE_DIR`, so BitBake finds them locally. Run 3 has an empty directory of its own and finds the same objects through HTTP, as a merge request would.

A run on a 10-core container, with OE-Core 6.0.5 plus a few later commits:

```text
Run  Role     Wanted  Local  Mirrors  Missed  Compiled  Seconds
1    writer      650      0      642       8         1       68
2    writer      650    466      184       0         0       59
3    reader      650      0      650       0         0       84
```

The 184 tasks that run 2 finds in a mirror come from your build directory. Run 1 saw that they were available, but did not need to copy them.

**Question 3.** It starts the server, parses all recipes because the parse cache has disappeared with the runner, computes the signatures, asks the hash equivalence server, and checks and unpacks the objects. This fixed cost does not depend on the size of the change.

**Question 4.** `training-hello` compiles in each run, and 8 tasks are missed each time, because the value enters the signature of `do_configure`, `do_compile`, and the tasks after them. Typical values in a real system are the pipeline number, the date, and the name of the branch or of the runner. Pass them to the image and not to a recipe that compiles ([Lab 4](../../lab-04-unexpected-rebuild/README.md)).

**Question 5.** The upstream server is only queried. The writer would store new equivalences in its private database, which is deleted with the runner. The objects would be in the shared cache, but other builds could not find many of them.

**Question 6.** In GitLab, the runner with the tag `yocto-writer` is protected, so it does not accept a job from an unprotected branch. In GitHub, the runner group accepts only this workflow on the `main` branch. Both are settings of the server and not of the repository. The author of the merge request cannot change them. The job stays in the queue until it is cancelled.

## Notes on the pipelines

- The build and the test share a job, because an ephemeral runner keeps nothing between jobs.
- `-R conf/testimage.conf` adds the test settings after all other configuration files. Developers do not get them by accident.
- On a writer, `ci/run.sh` sets `BB_HASHSERVE` to the team server. The user and the token are in `~/.netrc`. The machine name of this entry is the complete value of `BB_HASHSERVE`:

  ```text
  machine wss://hashserv.example.com login ci-writer password TOKEN
  ```

- The release job signs nothing. Add a separate job, on another runner, that takes the published files and has access to the key.
