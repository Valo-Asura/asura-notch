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

def sample():
    data = {}
    ticks = [int(x) for x in read('/proc/stat').splitlines()[0].split()[1:9]]
    data.update(total=sum(ticks), idle=sum(ticks[3:5]))
    mem = {line.split(':')[0]:int(line.split()[1]) for line in read('/proc/meminfo').splitlines()
           if line.startswith(('MemAvailable:', 'MemTotal:'))}
    data.update(ram=mem['MemTotal'],used=mem['MemTotal']-mem['MemAvailable'])
    fs = shutil.disk_usage('/')
    data.update(disk=fs.total, diskUsed=fs.used)
    for name in Path('/sys/class/hwmon').glob('hwmon*/name'):
        if read(name) in ('macsmc_soc_die', 'coretemp', 'k10temp'):
            v = read(name.parent/'temp1_input')
            if v.isnumeric():
                data['temp'] = round(int(v)/1000)
                break
    for path in Path('/sys/class/drm').glob('card*/device/agx_stats'):
        stats = dict(line.split() for line in read(path).splitlines() if len(line.split())==2)
        if 'busy_ns' in stats:
            data.update(busy=int(stats['busy_ns']), clock=time.monotonic_ns(), mhz=round(int(stats.get('requested_frequency_hz',0))/1e6))
            break
    data.update(model=read('/proc/device-tree/model') or platform.machine(),user=pwd.getpwuid(os.getuid()).pw_name,
                os=platform.freedesktop_os_release().get('NAME','Linux'), cores=os.cpu_count())
    print(json.dumps(data))

if __name__ == '__main__':
    sample()
