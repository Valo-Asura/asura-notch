from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest import mock

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'plugins/asura.bar/shell'))
import stats


class StatsTest(unittest.TestCase):
    def test_parse_cpu_ticks_and_missing_input(self):
        self.assertEqual(stats.cpu_times('cpu 10 2 3 85\n'),(100,85))
        self.assertEqual(stats.cpu_times('cpu 1 2 3 4 5 6 7 8 9 10\n'),(36,9))
        for bad in ('','loadavg 1 2','cpu 1 2 x 4\n','cpu 1 2 3\n'):
            self.assertEqual(stats.cpu_times(bad),(0,0))

    def test_parse_memory_with_fallback_and_missing_fields(self):
        self.assertEqual(stats.memory_kb('MemTotal: 1000 kB\nMemAvailable: 250 kB\n'),(1000,750))
        self.assertEqual(stats.memory_kb('MemTotal: 1000 kB\nMemFree: 100 kB\nBuffers: 50 kB\nCached: 200 kB\n'),(1000,650))
        self.assertEqual(stats.memory_kb('MemTotal: 1000 kB\nMemAvailable: 2000 kB\n'),(1000,0))
        self.assertEqual(stats.memory_kb('MemTotal: nope kB\nbroken\n'),(0,0))
        self.assertEqual(stats.memory_kb('MemAvailable: 250 kB\nMemFree: 100 kB\n'),(0,0))
        self.assertEqual(stats.memory_kb(''),(0,0))

    def test_sample_synthetic_root(self):
        with TemporaryDirectory() as temp:
            root = Path(temp)
            (root/'proc').mkdir()
            (root/'proc/stat').write_text('cpu 10 2 3 85\n')
            (root/'proc/meminfo').write_text('MemTotal: 2048 kB\nMemFree: 400 kB\nBuffers: 100 kB\nCached: 300 kB\n')
            (root/'proc/device-tree').mkdir()
            (root/'proc/device-tree/model').write_bytes(b'Demo Board\x00')
            gpu = root/'sys/class/drm/card0/device'
            gpu.mkdir(parents=True)
            (gpu/'agx_stats').write_text('busy_ns nope\nrequested_frequency_hz 1000000000\n')
            data = stats.sample(root)
            self.assertEqual((data['total'],data['idle']),(100,85))
            self.assertEqual((data['ram'],data['used']),(2048,1248))
            self.assertEqual(data['model'],'Demo Board')
            self.assertGreater(data['disk'],0)
            self.assertNotIn('busy',data)
            self.assertNotIn('temp',data)

    def test_sample_missing_files_and_os_release(self):
        with mock.patch.object(stats.platform,'freedesktop_os_release',side_effect=OSError), \
             mock.patch.object(stats.platform,'machine',return_value='demo-arch'):
            data = stats.sample('/nonexistent/asura-stats-root')
        self.assertEqual((data['total'],data['idle']),(0,0))
        self.assertEqual((data['ram'],data['used']),(0,0))
        self.assertEqual((data['disk'],data['diskUsed']),(0,0))
        self.assertEqual(data['model'],'demo-arch')
        self.assertEqual(data['os'],'Linux')
        self.assertEqual(data['cores'],stats.os.cpu_count() or 0)
