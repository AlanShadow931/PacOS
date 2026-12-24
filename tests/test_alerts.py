# SPDX-License-Identifier: GPL-3.0-or-later
"""PacOS Alerts is found by names spread over several files. A wrong one fails
silently: the windows would just stay as they are."""
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
read = lambda path: (ROOT / path).read_text()


class AlertsNames(unittest.TestCase):
    def test_the_environment_names_the_loader(self):
        key, = json.loads(read('components/pacos-alerts/src/loader.json'))['Keys']
        self.assertIn(f'QT_QPA_GENERIC_PLUGINS="{key}$', read('install.sh'))

    def test_both_installers_put_the_plugins_where_they_are_looked_for(self):
        parts = re.findall(r'QStringLiteral\("(pacos/\w+)"\)', read('components/pacos-alerts/src/loader.cpp'))
        self.assertEqual(sorted(parts), ['pacos/pacosalerts_auth', 'pacos/pacosalerts_widgets'])
        for part in parts:
            folder, name = part.split('/')
            self.assertIn(f'pacos-alerts" {name}.so {folder}', read('install.sh'))
        for path in [f'{part}.so' for part in parts] + ['generic/pacosalerts.so']:
            self.assertIn(f'/qt6/plugins/{path}"', read('scripts/install-system.sh'))

    def test_uninstalling_removes_what_was_installed(self):
        uninstall = read('uninstall.sh')
        for path in ('generic/pacosalerts.so', 'pacos/pacosalerts_widgets.so', 'pacos/pacosalerts_auth.so',
                     'env/pacos-alerts.sh'):
            self.assertIn(f'/{path}"', uninstall)

    def test_the_password_window_keeps_the_interface_of_the_agent(self):
        # What the agent (Plasma 6.3 to 6.8) sets, reads, connects to and calls.
        window = read('components/pacos-alerts/qml/QuickAuthDialog.qml')
        for name in ('password', 'inlineMessageType', 'inlineMessageText', 'identitiesModel', 'identitiesCurrentIndex',
                     'selectedIdentity', 'mainText', 'descriptionString', 'descriptionActionId', 'descriptionVendorName',
                     'descriptionVendorUrl'):
            self.assertRegex(window, rf'(?m)^    property (alias|\w+) {name}\b')
        for name in ('signal accept', 'signal reject', 'signal userSelected', 'function authenticationFailure', 'function request'):
            self.assertRegex(window, rf'(?m)^    {name}\(\)')


if __name__ == '__main__':
    unittest.main()
