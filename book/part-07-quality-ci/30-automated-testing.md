# Chapter 30. Automated testing

OE-Core contains test tools for each output of the build: packages, images, SDKs, and the build system itself. They share one framework and one result format. This chapter explains how they work, and how to add tests of your own.

## Objectives

After this chapter, you can:

- Package the test suite of a component, and run it on the target.
- Run a test suite against an image, on QEMU or on a board, from one command.
- Write an OEQA test case with the correct dependencies.
- Test an SDK, and test your own classes with `oe-selftest`.
- Decide what belongs in OEQA and what belongs in a hardware lab tool.

| Tool | What it tests | Where the test code runs |
|---|---|---|
| `ptest` | One component, with its upstream tests | On the target |
| `testimage` | An image that has booted | On the host, commands over SSH |
| `testsdk`, `testsdkext` | An SDK installer | On the host |
| `oe-selftest` | Recipes, classes, and tools | On the host, with nested builds |

## 30.1 `ptest`: writing, packaging, and running

Most upstream projects have a test suite. `make check` cannot run it in a cross build, because the programs are for the target. `ptest` solves this: the recipe compiles the tests, installs them in a `-ptest` package, and adds a script with a fixed name, `run-ptest`.

The class is active only with the `ptest` distro feature, which the defaults of OE-Core include:

```bitbake
# Excerpt of a recipe
SRC_URI += "file://run-ptest"

inherit ptest

# Compile the tests, but do not run them.
do_compile_ptest() {
    oe_runmake -C tests build-tests
}

do_install_ptest() {
    install -d ${D}${PTEST_PATH}/tests
    install -m 0755 ${B}/tests/test-parser ${D}${PTEST_PATH}/tests/
}

RDEPENDS:${PN}-ptest += "bash"
```

`PTEST_PATH` is `${libdir}/${BPN}/ptest`. The class installs `run-ptest` there. The script prints one line per test, in the format of Automake:

```bash
#!/bin/sh
# run-ptest: started by ptest-runner in the directory of the script
for t in tests/test-*; do
    if "$t" >"$t.log" 2>&1; then
        echo "PASS: $(basename "$t")"
    else
        echo "FAIL: $(basename "$t")"
        cat "$t.log"
    fi
done
```

The accepted words are `PASS`, `FAIL`, and `SKIP`. A script that prints none of them counts as an error in `testimage`, so a suite that crashes at start is noticed.

On the target, `ptest-runner` finds and runs the installed suites:

```bash
# On the target
ptest-runner -l              # list the suites
ptest-runner zlib busybox    # run two of them
ptest-runner -t 600          # run all, 600 seconds without output at most
```

To test one component in an image of its own, OE-Core creates one image target for each recipe that supports `ptest`:

```bash
# In the build directory
bitbake core-image-ptest-zlib
bitbake -c testimage core-image-ptest-zlib
```

> **Note:** `ptest` packages pull in compilers' helpers, Perl, or Python, and grow quickly. Use the image feature `ptest-pkgs` in test images only.

Run the ptests of the components that you patch, upgrade, or configure in an unusual way. The Yocto Project already runs the unmodified ones on its own builders.

## 30.2 `testimage` on QEMU and on hardware

`testimage` starts a machine with the image that you have built, connects to it, and runs test cases from the host.

```bitbake
# conf/local.conf
IMAGE_CLASSES += "testimage"
TEST_SUITES = "ping ssh parselogs systemd"
```

```bash
# In the build directory
bitbake training-image
bitbake -c testimage training-image
```

The task does not build the image. It tests the last image in the deploy directory, even if you have changed a recipe since then, so always build first. It reads the variables of the image build from the file `<image>.testdata.json` next to the image, and then runs these steps:

```mermaid
sequenceDiagram
    participant T as do_testimage
    participant L as Test loader
    participant Q as QemuRunner
    participant V as Virtual machine
    T->>L: Load TEST_SUITES from all layers
    L-->>T: Test cases, ordered by dependencies
    T->>Q: target.start()
    Q->>V: runqemu, console on a TCP port
    V-->>Q: Login prompt on the serial console
    Q-->>T: IP address of the target
    loop For each test case
        T->>V: Command over SSH
        V-->>T: Exit status and output
    end
    T->>Q: target.stop()
    T->>T: Write testresults.json
    Note over T: The task fails if a test failed
```

*Figure D30.2. A `testimage` run on QEMU.*

The variables that you will need:

| Variable | Purpose |
|---|---|
| `TEST_SUITES` | Modules to run. `auto` runs everything suitable |
| `TEST_QEMUBOOT_TIMEOUT` | Seconds to wait for the login prompt, 1000 by default |
| `TEST_OVERALL_TIMEOUT` | Limit for all the tests, none by default |
| `TEST_RUNQEMUPARAMS` | Options for `runqemu`, such as `slirp` or `kvm` |
| `TEST_QEMUPARAMS` | Options for QEMU itself, such as `-m 1024` |
| `TESTIMAGE_AUTO` | `1` runs the tests at the end of each image build |

By default, `runqemu` creates a network interface on the host, which needs root rights. In a container or on a CI runner, use the user-mode network of QEMU with `TEST_RUNQEMUPARAMS = "slirp"`. The class then uses the forwarded port for SSH without further settings.

> **Warning:** An unknown name in `TEST_SUITES` does not stop the task: at most, you get a warning. A typing error, or a layer missing in `bblayers.conf`, removes your tests, and the task still succeeds. In CI, check that the expected tests are in `testresults.json`, as the script of [Lab 13](../../labs/lab-13-image-test/README.md) does.

The tests log in as `root` without a password. `testimage` checks that `IMAGE_FEATURES` contains `allow-empty-password`, `empty-root-password`, and `allow-root-login`, and refuses to run otherwise.

> **Warning:** The image that you test is therefore not the image that you ship. Keep both recipes identical apart from these features: put the content in a common `.inc` file, and let the test image add the features. Then check the release image for the absence of an empty password.

### Results

Each run adds its results to `tmp/log/oeqa/testresults.json`. The directory next to it holds the task log and the boot log of QEMU. `resulttool` evaluates these files:

```bash
# In the build directory
resulttool report tmp/log/oeqa/testresults.json
resulttool regression baseline/testresults.json tmp/log/oeqa/testresults.json
resulttool junit tmp/log/oeqa/testresults.json      # for the CI system
```

### On hardware

With `TEST_TARGET = "simpleremote"`, the same tests run against a device that is already running the image:

```bitbake
TEST_TARGET = "simpleremote"
TEST_TARGET_IP = "192.168.1.40"
TEST_SERVER_IP = "192.168.1.10"
```

`simpleremote` neither installs the image nor controls the power. It cannot know whether the board runs the image that you have just built. Compare a build ID in the first test, or write a target class as shown in Section 30.5.

`testexport` serves a similar case: `bitbake -c testexport training-image` writes the tests, the data, and a runner to `tmp/testexport/training-image/`. You copy this directory to a machine in the lab that has no build environment, and run `./oe-test runtime` there.

## 30.3 The OEQA framework: test cases, targets, and dependencies

OEQA is a layer over the `unittest` module of Python. A test case for an image is a class that inherits from `OERuntimeTestCase`, and gets three useful attributes:

- `self.target` talks to the device: `run()`, `copyTo()`, `copyFrom()`.
- `self.td` is a dictionary with the variables of the image build.
- `self.tc.image_packages` is the set of installed packages.

```mermaid
classDiagram
    class OETarget {
        <<abstract>>
        +start()
        +stop()
        +run(cmd, timeout)
        +copyTo(local, remote)
        +copyFrom(remote, local)
    }
    class OESSHTarget {
        +ip
        +server_ip
    }
    class OEQemuTarget {
        +runner : QemuRunner
    }
    class OESerialTarget
    class TestCase["unittest.TestCase"]
    class OETestCase {
        +tc
        +td
        +logger
    }
    class OERuntimeTestCase {
        +target
    }
    class TrainingHelloTest {
        +test_default_greeting()
    }
    OETarget <|-- OESSHTarget
    OETarget <|-- OESerialTarget
    OESSHTarget <|-- OEQemuTarget
    TestCase <|-- OETestCase
    OETestCase <|-- OERuntimeTestCase
    OERuntimeTestCase <|-- TrainingHelloTest
    OERuntimeTestCase --> OETarget : target
```

*Figure D30.1. OEQA targets and test cases.*

The loader looks for modules in `lib/oeqa/runtime/cases/` of **every** layer in `BBLAYERS`. The file name without `.py` is the name to use in `TEST_SUITES`:

```python
# meta-acme/lib/oeqa/runtime/cases/gateway.py
from oeqa.core.decorator.depends import OETestDepends
from oeqa.core.decorator.data import skipIfNotFeature
from oeqa.runtime.case import OERuntimeTestCase
from oeqa.runtime.decorator.package import OERequirePackage


class GatewayTest(OERuntimeTestCase):

    @OETestDepends(['ssh.SSHTest.test_ssh'])
    @OERequirePackage(['acme-gateway'])
    def test_service_is_active(self):
        status, output = self.target.run('systemctl is-active acme-gateway')
        self.assertEqual(status, 0, msg='service state: %s' % output)

    @OETestDepends(['gateway.GatewayTest.test_service_is_active'])
    @skipIfNotFeature('ipv6', 'Test requires ipv6 in DISTRO_FEATURES')
    def test_listens_on_ipv6(self):
        status, output = self.target.run('wget -q -O - http://[::1]:8080/health')
        self.assertEqual(status, 0, msg=output)
        self.assertIn('ok', output)
```

The decorators express what a plain `unittest` cannot:

| Decorator | Effect |
|---|---|
| `OETestDepends(['module.Class.test'])` | Runs after this test, and is skipped if it did not pass |
| `OEHasPackage(['pkg'])` | **Skips** if none of the packages is installed |
| `OERequirePackage(['pkg'])` | **Fails** if none of the packages is installed |
| `skipIfNotFeature('feature', 'reason')` | Skips without this distro or image feature |
| `OETimeout(30)` | Fails after 30 seconds |

The difference between the two package decorators matters. A generic test uses `OEHasPackage`, so that it can be offered to any image. A product test uses `OERequirePackage`: when somebody removes the package from the image, a skipped test looks like success, and a failed one does not.

The modules named in dependencies must be in `TEST_SUITES` too. Otherwise, the loader stops with the message `TestCase ... depends on ... and isn't available`.

Some rules for good tests:

- Test behavior, not presence. A package manifest already proves that a file is installed.
- `run()` returns a status and output, and raises nothing when the command fails. Check the status in each test.
- Do not use fixed delays. Wait for a condition, with a limit.
- Clean up in `tearDownClass()` or with `addCleanup()`. All the tests share one boot of the machine.

## 30.4 `testsdk` and `oe-selftest`

### `testsdk`

`bitbake -c testsdk <image>` installs the SDK from `tmp/deploy/sdk/` into a temporary directory and runs the modules in `lib/oeqa/sdk/cases/` of all layers. A test derives from `OESDKTestCase`. Its method `self._run()` runs a command in a shell that has loaded the environment script:

```python
# meta-acme/lib/oeqa/sdk/cases/libacme.py
import os
from oeqa.sdk.case import OESDKTestCase


class LibAcmeTest(OESDKTestCase):

    def test_link_with_libacme(self):
        source = os.path.join(self.tc.sdk_dir, 'acme.c')
        with open(source, 'w') as f:
            f.write('#include <acme.h>\nint main(void) { return acme_init(); }\n')
        self._run('$CC %s -o %s $(pkg-config --cflags --libs acme)' % (source, source[:-2]))
```

One such test proves that a partner can use your library: the header, the link, the `.pc` file, and the sysroot are all covered. `TESTSDK_SUITES` limits the modules, and is empty by default, which means all of them. `testsdkext` does the same for the extensible SDK.

### `oe-selftest`

`oe-selftest` tests the build system. A test changes the configuration, runs BitBake, and checks the result. Use it for the classes and tools of your own layers. It looks for modules in `lib/oeqa/selftest/cases/` of each layer:

```python
# meta-acme/lib/oeqa/selftest/cases/acme_signing.py
from oeqa.selftest.case import OESelftestTestCase
from oeqa.utils.commands import bitbake


class AcmeSigningTests(OESelftestTestCase):

    def test_missing_key_stops_the_build(self):
        self.write_config('ACME_SIGN_KEY = "/nonexistent"')
        result = bitbake('acme-firmware', ignore_status=True)
        self.assertNotEqual(result.status, 0)
        self.assertIn('signing key not found', result.output)
```

```bash
# In the build directory
oe-selftest -l                                # list the tests
oe-selftest -r acme_signing                   # run one module
oe-selftest -r wic bblayers -j 4              # two modules, four processes
```

The tool copies your configuration to a second build directory and works there. It also refuses to run with some settings in `local.conf`, because they would change the results. Before you upgrade OE-Core, run the modules for the features you rely on, such as `wic` or `fitimage`, with your own distro.

## 30.5 Hardware-in-the-loop with labgrid or LAVA

QEMU does not have your boot ROM, your power supply, or your Ethernet PHY. For these you need boards that a computer can control: a switched power outlet, a serial console, a way to write the boot medium, and a network connection.

Two open source projects manage such boards:

| | labgrid | LAVA |
|---|---|---|
| Form | Python library, command-line client, and `pytest` plugin | Server with a scheduler, a web interface, and a results database |
| Unit of work | A **place**, reserved by a person or a job | A **job**, described in YAML and put in a queue |
| Steps | Free: your code uses drivers for power, console, and storage | Fixed pipeline of `deploy`, `boot`, and `test` actions |
| Fits | A small or medium lab, developers and CI on the same boards | Many boards and device types, large test campaigns |

Neither one replaces OEQA. They bring the board into a known state, and `testimage` can take over from there. A target class makes the connection. The loader searches `lib/oeqa/controllers/` in the layers for a class whose name is the value of `TEST_TARGET`:

```python
# meta-acme/lib/oeqa/controllers/acmelab.py
import subprocess
import time
from oeqa.core.target.ssh import OESSHTarget


class AcmeLabTarget(OESSHTarget):
    """Board in the lab, controlled with labgrid. LG_PLACE selects it."""

    def __init__(self, logger, ip, server_ip, rootfs='', **kwargs):
        super().__init__(logger, ip, server_ip, **kwargs)
        self.image = rootfs

    def _labgrid(self, *args):
        subprocess.run(['labgrid-client', *args], check=True, timeout=900)

    def start(self, **kwargs):
        self._labgrid('acquire')
        self._labgrid('power', 'off')
        self._labgrid('write-image', self.image)
        self._labgrid('power', 'on')
        deadline = time.monotonic() + 180
        while time.monotonic() < deadline:
            status, _ = self.run('true', timeout=10, ignore_ssh_fails=True)
            if status == 0:
                return
            time.sleep(5)
        raise RuntimeError('the board did not answer over SSH')

    def stop(self, **kwargs):
        self._labgrid('power', 'off')
        self._labgrid('release')
```

```bitbake
# conf/local.conf
TEST_TARGET = "AcmeLabTarget"
TEST_TARGET_IP = "192.168.1.40"
TEST_SERVER_IP = "192.168.1.10"
# BitBake filters the PATH and the environment of its tasks.
HOSTTOOLS += "labgrid-client"
export LG_PLACE = "gateway-3"
```

The directory `lib/oeqa/controllers/` needs an empty `__init__.py`. The `rootfs` argument is the image of the first type in `IMAGE_FSTYPES`, so list the disk image for the board first. The code above is an illustration: it depends on your boards, and was not run on hardware for this course.

> **Note:** `meta-yocto-bsp` still contains older controllers for a BeagleBone and for PCs. They use a previous version of this interface. Do not take them as a model.

Do not run everything on hardware. A practical split:

1. **On every merge request:** QEMU, with a short suite. No waiting for a board.
2. **On the main branch, or each night:** the same suite and the tests of the peripherals, on one board of each type.
3. **For a release candidate:** power cuts during an update, long runs, temperature, on several boards.

A lab is a system to maintain. When a test fails, the first question is whether the product or the lab is at fault. Run a trivial test on each board every day (power, console, login), and take a board out of service automatically when it fails.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `File ....testdata.json not found` | The image has not been built, or the deploy directory was cleaned | Build the image, then run the task |
| `Task do_testimage does not exist` | `testimage` is not in `IMAGE_CLASSES` | Add it to `local.conf` |
| `When TEST_TARGET is 'qemu', IMAGE_FEATURES need to include ...` | The image has no empty root password | Use a test image with these features |
| `ssh` is not found in `HOSTTOOLS` | No SSH client on the build host or in the container | Install it: the class adds `ssh`, `scp`, and `ip` to the required tools |
| Timeout before the login prompt | No KVM, or an overloaded host | Raise `TEST_QEMUBOOT_TIMEOUT`, and read `qemu_boot_log` |
| The task passes, but your test is not in the report | Wrong module name in `TEST_SUITES`, or the layer is not active | Compare the name with the file name without `.py` |
| A test is always skipped | A dependency did not pass, or the package is missing | Read the reason in `testresults.json` |
| `ptests which had no test results` | `run-ptest` prints no `PASS` or `FAIL` line | Correct the output format of the script |

## Summary

- `ptest` runs the upstream tests of a component on the target.
- `testimage` boots the image and runs OEQA cases over SSH. It does not build the image, so build first.
- Test modules come from all layers. Use `OETestDepends` for the order, and `OERequirePackage` in product tests.
- `testsdk` and `oe-selftest` apply the same framework to the SDK and to your classes.
- labgrid or LAVA control the boards. A small target class connects them to `testimage`.

Practice with [Lab 13](../../labs/lab-13-image-test/README.md).

## Review questions

1. Why can the test suite of a component not simply run in `do_compile`?
2. You correct a recipe and start `bitbake -c testimage <image>` at once. The test still fails. Why?
3. When do you use `OEHasPackage`, and when `OERequirePackage`?
4. A test depends on `ssh.SSHTest.test_ssh`, but `TEST_SUITES` contains only your module. What happens?
5. What does `simpleremote` not do, and why is this a risk in CI?
6. Your CI containers have no root rights and no `/dev/kvm`. Which settings make `testimage` work?
