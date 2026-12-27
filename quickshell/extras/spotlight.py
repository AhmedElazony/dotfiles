"""Control the existing Spotlight user units without starting a second scheduler."""
import json
import os
from pathlib import Path
import re
import subprocess
import sys

TIMER = 'spotlight-wallpaper.timer'
SERVICE = 'spotlight-wallpaper.service'
INTERVALS = (15, 30, 60, 75, 120, 240)


def systemctl(*args):
    return subprocess.run(['systemctl', '--user', *args], check=True, text=True,
                          capture_output=True, timeout=15, env=dict(os.environ, LC_ALL='C')).stdout


def status():
    timer, service = systemctl('show', TIMER, SERVICE, '-p',
        'Id,LoadState,ActiveState,TimersMonotonic,Result').strip().split('\n\n')
    if 'LoadState=loaded' not in timer or 'LoadState=loaded' not in service:
        raise ValueError('Spotlight timer or service is missing.')
    active = 'ActiveState=active' in timer
    interval = re.search(r'OnUnitActiveUSec=([^;]+)', timer)
    minutes = sum(int(n) * {'h': 60, 'min': 1, 'd': 1440}[unit]
                  for n, unit in re.findall(r'(\d+)(min|h|d)', interval[1])) if interval else 0
    entries = json.loads(systemctl('list-timers', '--all', '-o', 'json', TIMER)) if active else []
    return dict(active=active, minutes=minutes, next=(entries[0].get('next') or 0) // 1000 if entries else 0,
                updating='ActiveState=activating' in service, failed='ActiveState=failed' in service)


def set_interval(minutes):
    if minutes not in INTERVALS:
        raise ValueError('Unsupported rotation interval.')
    folder = Path.home() / '.config/systemd/user' / (TIMER + '.d')
    folder.mkdir(parents=True, exist_ok=True)
    path = folder / '90-quickshell.conf'
    # An empty timer directive clears all monotonic triggers, including OnBootSec.
    if minutes == 75:
        path.unlink(missing_ok=True)
    else:
        temp = path.with_suffix('.tmp')
        temp.write_text(f'[Unit]\nDescription=Spotlight every {minutes} minutes\n\n'
                        f'[Timer]\nOnUnitActiveSec=\nOnBootSec=30s\nOnUnitActiveSec={minutes}min\n')
        temp.replace(path)
    systemctl('daemon-reload')


def run(action):
    if action == 'pause':
        systemctl('disable', '--now', TIMER)
    elif action == 'resume':
        systemctl('enable', '--now', '--no-block', TIMER)
    elif action == 'next':
        systemctl('start', '--no-block', SERVICE)
    elif action != 'status':
        set_interval(int(action))
    return status()


if __name__ == '__main__':
    try:
        print(json.dumps(run(sys.argv[1])))
    except (OSError, ValueError, subprocess.SubprocessError) as exc:
        print(json.dumps({'error': str(exc)}))
