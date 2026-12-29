# Appendix G.7. Answers to the review questions of Part VII

## Chapter 29

1. The file that `do_install` created is in no package, so it never reaches the target: `INSANE_SKIP` hides that, and the image lacks the file. Either the file is needed, and you add it to `FILES` of the correct package, or it is not needed, and `do_install` must not install it.
2. Use the layer override in the distro configuration: `ERROR_QA:append:layer-<collection> = " <check>"`, and remove the check from `WARN_QA` in the same way. Recipes from other layers keep the global setting.
3. It shows changes that are legal but unexpected: a file that disappeared, a new dependency that pulls in more packages, a package or image that grew, or an option that a new version enables by default. QA checks look at one build and have no reference.
4. Hash equivalence and early cutoff (a rebuild gives a different output hash, so everything that depends on it rebuilds), and the size of delta updates. The proof that a binary comes from given sources is lost too.
5. If the program uses the compiler macros `__DATE__` or `__TIME__`, they show `SOURCE_DATE_EPOCH`, which is computed from the sources and can be an arbitrary old date. Set `SOURCE_DATE_EPOCH` in the recipe to a date that has a meaning, such as the date of the release.
6. Use `pybootchartgui` on the directory in `tmp/buildstats/`. Expect long periods in which a single task or a few tasks run: the critical path limits the build, and more cores do not shorten it.

## Chapter 30

1. The test programs are compiled for the target, and the build host cannot run them, except through emulation. They also need the environment of the target: its libraries, kernel, and devices. `ptest` therefore packages them and runs them there.
2. The task tests the image that is in the deploy directory and does not build a new one. Run `bitbake <image>` first, or set `TESTIMAGE_AUTO = "1"` to run the tests after each image build.
3. `OEHasPackage` skips the test when the package is absent, which suits generic tests for any image. `OERequirePackage` fails it, which suits a product, where a missing package is a defect.
4. The loader stops with an error: the dependency is not available. Add `ssh` and also `ping`, on which `ssh` depends, to `TEST_SUITES`.
5. It does not write the image to the device and does not control its power. The board may still run the image of an earlier build, so the tests can pass without having tested the new one. Check a build ID first, or write a target class that deploys the image.
6. `TEST_RUNQEMUPARAMS = "slirp"` avoids the TAP interface and root rights. Without KVM, QEMU emulates the processor, so raise `TEST_QEMUBOOT_TIMEOUT` if the boot is slow. An SSH client must be in the container.

## Chapter 31

1. The author of a merge request can store an object with manipulated content under the hash of a correct task. Every later build, including the release, unpacks this object without compiling anything. Neither the sources nor the signatures show a difference.
2. The upstream server is only queried. New equivalences go to the local server of each machine and stay there. The writers must set `BB_HASHSERVE` to the address of the team server.
3. The merge request can change the pipeline file and the script. The protection must be outside the repository: runners that accept only protected branches, and a cache volume and tokens that only these runners have.
4. The download directory must be in the backup, because sources disappear from their servers. The published artifacts and the signing keys as well. Shared state and the hash equivalence database cost only time.
5. All sources (archived `DL_DIR` with mirror tarballs), the build host (container image by digest), the configuration of the build, and the signing keys and certificates.
6. The build executes code from many projects and from the recipes. With access to the key, any of them could sign anything or copy the key. The signing stage handles finished artifacts and runs no code from the sources.
