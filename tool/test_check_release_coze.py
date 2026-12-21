"""Release scanner regression tests using synthetic files only."""
import base64
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import zipfile


class ReleaseScannerTest(unittest.TestCase):
    def test_ignores_names_but_detects_hosts_and_secrets(self):
        script = Path(__file__).with_name('check_release_coze.py')
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            token = b'example_test_value_12345'
            env = root / 'local.config'
            env.write_bytes(b'COZE_API_TOKEN=' + token)
            archive = root / 'example.ipa'
            with zipfile.ZipFile(archive, 'w') as app:
                app.writestr('App', b'COZE_API_TOKEN\0COZE_DEEP_CBT_API_TOKEN\0'
                             b'SARAH_COZE_TOKEN\0.coze.site\0COZE_API_TOKEN=""')

            def scan():
                return subprocess.run(
                    [sys.executable, script, archive, '--env', env],
                    capture_output=True, text=True, check=False)

            self.assertEqual(scan().returncode, 0)
            files = {
                'host': b'https://example-123.coze.site/api',
                'json': b'{"COZE_DEEP_CBT_API_TOKEN": "another_test_value"}',
                'raw': token,
                'encoded': base64.b64encode(token),
                'utf16': token.decode().encode('utf-16-le'),
                'assets/.env': b'',
            }
            with zipfile.ZipFile(archive, 'a') as app:
                for name, data in files.items():
                    app.writestr(name, data)
            result = scan()
            self.assertEqual(result.returncode, 1)
            self.assertEqual(set(result.stdout.splitlines()[1:]), set(files))
            self.assertNotIn(token.decode(), result.stdout + result.stderr)
