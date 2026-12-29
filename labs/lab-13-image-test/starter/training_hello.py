#
# SPDX-License-Identifier: MIT
#
# Lab 13 starter: runtime tests for training-hello.
# Copy this file to meta-training/lib/oeqa/runtime/cases/ and complete it.

from oeqa.runtime.case import OERuntimeTestCase


class TrainingHelloTest(OERuntimeTestCase):

    # TODO 1: run only after the SSH test has passed.
    # TODO 2: fail, and do not skip, when training-hello is not in the image.
    def test_default_greeting(self):
        status, output = self.target.run('training-hello')
        # TODO 3: check the exit status and the exact output.
        self.fail('not written yet')

    # TODO 4: test_named_greeting: pass an argument that contains a space.

    # TODO 5: test_library_from_libdir: check that the shared library is
    # installed in the libdir of the build, taken from self.td.
