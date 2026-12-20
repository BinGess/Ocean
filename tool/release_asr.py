"""Validate release ASR settings without printing credentials."""
import argparse
import base64
import json
import os
from pathlib import Path

REQUIRED = ('DOUBAO_ASR_APP_KEY', 'DOUBAO_ASR_ACCESS_KEY')
ALLOWED = {*REQUIRED, 'DOUBAO_ASR_RESOURCE_ID'}


def read_config():
    path = Path(os.environ.get('OCEAN_ASR_FILE') or '~/.config/ocean/asr.json').expanduser()
    try:
        data = json.loads(path.read_text(encoding='utf-8'))
    except (OSError, ValueError):
        raise SystemExit('error: Cannot read ASR JSON. See README.md for OCEAN_ASR_FILE.')
    if not isinstance(data, dict) or data.keys() - ALLOWED:
        raise SystemExit('error: Only ASR settings are allowed in the release file.')
    if any(not isinstance(v, str) or not v.strip() or v != v.strip() for v in data.values()):
        raise SystemExit('error: ASR values must be non-empty strings without surrounding whitespace.')
    if not all(key in data for key in REQUIRED):
        raise SystemExit('error: Both ASR keys are required. See README.md.')
    return path, data


def xcode_build(data):
    # Replace ASR settings left by a previous flutter run. Preserve the SDK defines.
    defines = []
    for encoded in os.environ.get('DART_DEFINES', '').split(','):
        if not encoded:
            continue
        try:
            key = base64.b64decode(encoded, validate=True).decode().partition('=')[0]
        except ValueError:
            raise SystemExit('error: Invalid DART_DEFINES.')
        if 'COZE' in key.upper():
            raise SystemExit('error: Remove client Coze defines before archiving.')
        if key not in ALLOWED:
            defines.append(encoded)
    for key, value in data.items():
        defines.append(base64.b64encode(f'{key}={value}'.encode()).decode())
    os.environ['DART_DEFINES'] = ','.join(defines)
    backend = Path(os.environ['FLUTTER_ROOT']) / 'packages/flutter_tools/bin/xcode_backend.sh'
    os.execl('/bin/sh', 'sh', str(backend), 'build')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('target', choices=['ipa', 'ios', 'apk', 'appbundle', 'xcode', 'check'])
    args, extra = parser.parse_known_args()
    path, config = read_config()
    if args.target == 'xcode':
        xcode_build(config)
    elif args.target != 'check':
        if any(arg.startswith('--dart-define') for arg in extra):
            parser.error('Use only the ASR JSON file for release defines.')
        os.environ['OCEAN_ASR_FILE'] = str(path.resolve())
        os.execvp('flutter', ['flutter', 'build', args.target, '--release',
                              f'--dart-define-from-file={path.resolve()}', *extra])
