#
# SPDX-License-Identifier: MIT
#
# Runtime acceptance tests of the ACME gateway.

import json

from oeqa.core.decorator.depends import OETestDepends
from oeqa.runtime.case import OERuntimeTestCase


class AcmeGatewayTest(OERuntimeTestCase):

    def check(self, command):
        status, output = self.target.run(command)
        self.assertEqual(status, 0, msg='%s: %s' % (command, output))
        return output

    @OETestDepends(['ssh.SSHTest.test_ssh'])
    def test_health_check(self):
        self.check('systemctl is-active acme-health.service')

    @OETestDepends(['ssh.SSHTest.test_ssh'])
    def test_root_is_read_only(self):
        options = self.check("awk '$2 == \"/\" {print $4}' /proc/mounts")
        self.assertIn('ro', options.split(','))

    @OETestDepends(['acme_gateway.AcmeGatewayTest.test_health_check'])
    def test_telemetry_record(self):
        record = json.loads(self.check('cat /data/telemetry/status.json'))
        self.assertGreater(record['uptime'], 0)

    @OETestDepends(['acme_gateway.AcmeGatewayTest.test_health_check'])
    def test_slot_marked_good(self):
        status = json.loads(self.check('rauc status --output-format=json'))
        booted = [slot for entry in status['slots'] for slot in entry.values()
                  if slot['state'] == 'booted']
        self.assertEqual(len(booted), 1)
        self.assertEqual(booted[0]['boot_status'], 'good')

    @OETestDepends(['ssh.SSHTest.test_ssh'])
    def test_no_failed_unit(self):
        output = self.check('systemctl list-units --failed --no-legend --plain')
        self.assertEqual(output.strip(), '')
