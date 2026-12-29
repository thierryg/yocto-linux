#
# SPDX-License-Identifier: MIT
#
# Lab 13 solution: runtime tests for training-hello.

import os

from oeqa.core.decorator.depends import OETestDepends
from oeqa.runtime.case import OERuntimeTestCase
from oeqa.runtime.decorator.package import OERequirePackage


class TrainingHelloTest(OERuntimeTestCase):

    @OETestDepends(['ssh.SSHTest.test_ssh'])
    @OERequirePackage(['training-hello'])
    def test_default_greeting(self):
        status, output = self.target.run('training-hello')
        self.assertEqual(status, 0, msg='training-hello failed: %s' % output)
        self.assertEqual(output, 'Hello, Yocto!')

    @OETestDepends(['training_hello.TrainingHelloTest.test_default_greeting'])
    def test_named_greeting(self):
        status, output = self.target.run('training-hello "Ada Lovelace"')
        self.assertEqual(status, 0, msg='training-hello failed: %s' % output)
        self.assertEqual(output, 'Hello, Ada Lovelace!')

    @OETestDepends(['training_hello.TrainingHelloTest.test_default_greeting'])
    def test_library_from_libdir(self):
        # self.td holds the variables of the image build, so the test follows
        # a distro that uses /usr/lib64 without a change.
        library = os.path.join(self.td['libdir'], 'libgreeting.so.1')
        status, output = self.target.run('test -f %s' % library)
        self.assertEqual(status, 0, msg='%s is missing: %s' % (library, output))
