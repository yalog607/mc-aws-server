#!/usr/bin/env python3
"""One timer invocation; errors never count as zero players."""
import fcntl
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path
from minecraft_rcon import command

BASE = Path(__file__).resolve().parent
STATE_DIR = Path(os.environ.get('IDLE_STATE_DIR', '/var/tmp/minecraft-monitor-1000'))
REGION = os.environ.get('AWS_REGION', 'us-east-1')
INSTANCE = os.environ.get('INSTANCE_ID', 'i-0a83e31f2de7f195e')
GRACE = int(os.environ.get('GRACE_SECONDS', '600'))
IDLE = int(os.environ.get('IDLE_SECONDS', '900'))


def players():
    response = command('list')
    match = re.search(r'There are (\d+) of a max of \d+ players online', response)
    if not match:
        raise RuntimeError('Unrecognized player list response: ' + response[:200])
    return int(match.group(1))


def main():
    STATE_DIR.mkdir(mode=0o700, parents=True, exist_ok=True)
    with (STATE_DIR / 'lock').open('w') as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            print('Monitor already running'); return
        state_file = STATE_DIR / 'idle.json'
        boot_id = Path('/proc/sys/kernel/random/boot_id').read_text().strip()
        now = time.monotonic()
        try:
            state = json.loads(state_file.read_text())
            if state.get('boot_id') != boot_id or now - state['last_check'] > 120:
                state = {}
        except (OSError, ValueError, KeyError, TypeError):
            state = {}
        try:
            count = players()
        except Exception:
            state_file.unlink(missing_ok=True)
            raise
        try:
            subprocess.run(['aws', 'cloudwatch', 'put-metric-data', '--namespace', 'GameServer/Metrics',
                '--metric-name', 'PlayerCount', '--dimensions', f'InstanceId={INSTANCE}',
                '--value', str(count), '--unit', 'Count', '--region', REGION], check=True, timeout=30)
        except (subprocess.SubprocessError, OSError):
            state_file.unlink(missing_ok=True)
            raise
        idle_since = (state.get('idle_since') if state.get('idle_since') is not None else now) if count == 0 else None
        state_file.write_text(json.dumps({'boot_id': boot_id, 'last_check': now, 'idle_since': idle_since}))
        elapsed = now - idle_since if idle_since is not None else 0
        print(f'players={count} uptime={int(now)}s idle={int(elapsed)}s', flush=True)
        if count != 0 or now < GRACE or elapsed < IDLE:
            return
        if os.environ.get('AUTO_STOP', '0') != '1':
            print('Idle threshold reached; dry run, auto-stop disabled'); return
        subprocess.run([str(BASE / 'backup.sh')], check=True, timeout=1800)
        if players() != 0:
            state_file.unlink(missing_ok=True)
            print('Player joined during backup; stop cancelled'); return
        print('Backup succeeded; stopping instance', flush=True)
        subprocess.run(['sudo', '-n', '/usr/bin/systemctl', 'poweroff'], check=True, timeout=30)


if __name__ == '__main__':
    try:
        main()
    except Exception as exc:
        print(f'Monitor error: {exc}', file=sys.stderr)
        sys.exit(1)
