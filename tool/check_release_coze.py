"""Scan an unpacked iOS app or an IPA/APK/AAB without printing credentials."""
import argparse
import base64
from pathlib import Path
import re
import zipfile

parser = argparse.ArgumentParser()
parser.add_argument('artifact', type=Path)
parser.add_argument('--env', type=Path, default=Path('.env'))
args = parser.parse_args()

# Dart snapshots may retain EnvConfig keys and a suffix used for URL checks.
# Only flag concrete hosts or populated assignments, not standalone constants.
host = re.compile(rb'(?i)\b[a-z0-9][a-z0-9-]{0,62}\.coze\.site\b')
assignment = re.compile(
    rb'''(?:COZE_(?:[A-Z0-9]+_)*TOKEN|SARAH_COZE_TOKEN)["']?\s*[:=]\s*["']?[A-Za-z0-9_+/-]{8,}'''
)
needles = set()
tokens = set()
if args.env.is_file():
    for line in args.env.read_text().splitlines():
        key, _, value = line.partition('=')
        if 'COZE' in key and key.strip().endswith('TOKEN'):
            token = value.strip().strip(chr(34) + chr(39)).encode()
            if len(token) >= 16:
                tokens.add(token)
for token in tokens:
    needles.update((token, base64.b64encode(token), token.decode().encode('utf-16-le')))
# Coze-issued JWTs can outlive local configuration changes.
jwt = re.compile(rb'eyJ[0-9A-Za-z_-]{10,}\.([0-9A-Za-z_-]{20,})\.[0-9A-Za-z_-]{20,}')
hits = set()
count = 0

def scan(name, data):
    global count
    count += 1
    if Path(name).name == '.env' or Path(name).name.startswith('.env.'):
        hits.add(name)
    if (any(needle in data for needle in needles)
            or (b'COZE_' in data and assignment.search(data))
            or (b'.coze.site' in data.lower() and host.search(data))):
        hits.add(name)
    for payload in jwt.findall(data):
        if len(payload) % 4 != 1 and b'coze.' in base64.urlsafe_b64decode(payload + b'==='):
            hits.add(name)

if args.artifact.is_dir():
    for file in args.artifact.rglob('*'):
        if file.is_file() and not file.is_symlink():
            scan(str(file.relative_to(args.artifact)), file.read_bytes())
else:
    with zipfile.ZipFile(args.artifact) as archive:
        for entry in archive.infolist():
            if not entry.is_dir():
                scan(entry.filename, archive.read(entry))
print(f'Files checked: {count}, known Coze tokens: {len(tokens)}, flagged files: {len(hits)}')
for name in sorted(hits):
    print(name)
if hits or not count:
    raise SystemExit(1)
