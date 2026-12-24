"""One local, read-only snapshot for the visible System tab."""
import json
import os
import platform
import pwd
import shutil
import time
from pathlib import Path


def read(path):
    try:
        return Path(path).read_text().strip().strip('\x00')
    except OSError:
        return ''


def cpu_times(text):
    lines = text.splitlines()
    if not lines or not lines[0].startswith('cpu '):
        return 0, 0
    parts = lines[0].split()[1:9]
    if len(parts) < 4:
        return 0, 0
    try:
        ticks = [int(x) for x in parts]
    except ValueError:
        return 0, 0
    return sum(ticks), sum(ticks[3:5])


def memory_kb(text):
    values = {}
    for line in text.splitlines():
        key, sep, rest = line.partition(':')
        fields = rest.split()
        if not sep or not fields:
            continue
        try:
            values[key.strip()] = int(fields[0])
        except ValueError:
            continue
    total = max(0, values.get('MemTotal', 0))
    if not total:
        return 0, 0
    available = values.get('MemAvailable')
    if available is None:
        available = sum(values.get(k, 0) for k in ('MemFree', 'Buffers', 'Cached'))
    available = min(total, max(0, available))
    return total, total - available


def os_name():
    try:
        return platform.freedesktop_os_release().get('NAME') or 'Linux'
    except (OSError, ValueError):
        return 'Linux'


def user_name():
    try:
        return pwd.getpwuid(os.getuid()).pw_name
    except KeyError:
        return os.environ.get('USER', '')


def sample(root='/'):
    base = Path(root)
    data = {}
    total, idle = cpu_times(read(base / 'proc/stat'))
    data.update(total=total, idle=idle)
    ram, used = memory_kb(read(base / 'proc/meminfo'))
    data.update(ram=ram, used=used)
    try:
        fs = shutil.disk_usage(root)
        data.update(disk=fs.total, diskUsed=fs.used)
    except OSError:
        data.update(disk=0, diskUsed=0)
    for name in (base / 'sys/class/hwmon').glob('hwmon*/name'):
        if read(name) in ('macsmc_soc_die', 'coretemp', 'k10temp'):
            v = read(name.parent / 'temp1_input')
            if v.isnumeric():
                data['temp'] = round(int(v) / 1000)
                break
    for path in (base / 'sys/class/drm').glob('card*/device/agx_stats'):
        stats = dict(line.split() for line in read(path).splitlines() if len(line.split()) == 2)
        if 'busy_ns' not in stats:
            continue
        try:
            busy = int(stats['busy_ns'])
            mhz = round(int(stats.get('requested_frequency_hz', '0') or 0) / 1e6)
        except ValueError:
            continue
        data.update(busy=busy, clock=time.monotonic_ns(), mhz=mhz)
        break
    data.update(model=read(base / 'proc/device-tree/model') or platform.machine(),
                user=user_name(), os=os_name(), cores=os.cpu_count() or 0)
    return data


if __name__ == '__main__':
    print(json.dumps(sample()))
