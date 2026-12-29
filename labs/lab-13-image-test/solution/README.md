# Lab 13. Solution

[`training_hello.py`](training_hello.py) is the complete test module, and [`testimage.conf`](testimage.conf) contains the settings for `conf/local.conf`.

## Answers

**Question 1.** `IMAGE_FEATURES` contains `allow-empty-password`, `empty-root-password`, and `allow-root-login`. Without them, `testimage` stops before it starts QEMU, with a message that names the missing features. A product image must not contain them, so test a variant of it.

**Question 2.** By default, `runqemu` uses a TAP interface, which needs root rights on the host, once or for each start. With `slirp`, QEMU translates the network connections itself in user mode, and forwards a local port to the SSH port of the target. This also works in an unprivileged container.

**Question 3.** The task succeeds, and reports only the two tests of `ping` and `ssh`. The hyphen gives a warning, because it is not allowed in a module name. Another typing error, such as `training_helo`, matches no module and does not stop the task either. The error looks like a success. Do not trust the exit status alone: compare the list of tests in `testresults.json` with the list you expect. `verify.sh` does this, and reports `not run` for a missing test.

**Question 4.** `test_default_greeting` fails, because `OERequirePackage` does not find the package. The two other tests depend on it, so they are skipped, and the task fails. With `OEHasPackage`, all three tests are skipped and the task succeeds: the program has disappeared from the image, and nobody is told.

## Remarks

- `test_default_greeting` compares the whole output and not a part of it. A second line, such as a warning of the dynamic loader, is a defect too.
- The tests name the program without a path, as a user would. The test of the library uses `self.td['libdir']`, so it stays correct for a distro with `/usr/lib64`.
- `self.target.run()` never raises an exception because of the exit status. A test that ignores `status` passes when the command is missing.
