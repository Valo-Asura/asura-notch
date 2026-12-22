import datetime as dt
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import threading
import unittest

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'study'))
from model import Notebook, advance
import gym


class StudyTest(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = Path(tmp.name)/'note.md'
        self.path.write_text('## Topics\n- [ ] A · Q · A\n- [ ] B\n## DSA\n- [ ] Code\n'
                             '## Study sessions\n\n## Journal\nKeep this\n')

    def test_advance_and_reopen(self):
        Notebook(self.path).toggle('Topics',0)
        first = Notebook(self.path)
        rows = first.rows['Topics']
        self.assertEqual(rows[0]['date'], str(dt.date.today()))
        self.assertEqual(advance(rows),1)
        first.toggle('Topics',1)
        self.assertEqual(advance(Notebook(self.path).rows['Topics']),-1)
        Notebook(self.path).toggle('Topics',0)
        self.assertEqual(advance(Notebook(self.path).rows['Topics'],1),0)
        self.assertIn('- [ ] A · Q · A\n',self.path.read_text())

    def test_dsa_and_timer(self):
        Notebook(self.path).toggle('DSA',0)
        self.assertEqual(Notebook(self.path).streak(),1)
        Notebook(self.path).record(4)
        Notebook(self.path).record(15)
        self.assertEqual(Notebook(self.path).minutes[str(dt.date.today())],19)
        self.assertTrue(self.path.read_text().endswith('## Journal\nKeep this\n'))

    def test_external_edit(self):
        first = Notebook(self.path)
        self.path.write_text('## DSA\n- [x] Hand edit\n')
        with self.assertRaises(ValueError):
            first.toggle('DSA',0)
        self.assertTrue(Notebook(self.path).rows['DSA'][0]['done'])

    def test_calendar(self):
        class Handler(BaseHTTPRequestHandler):
            def log_message(self,*args):
                pass

            def do_GET(self):
                self.send_response(200)
                self.end_headers()
                self.wfile.write(b'BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nDTSTART;VALUE=DATE:20261221\r\n'
                                 b'SUMMARY:Strength\r\nEND:VEVENT\r\nBEGIN:VEVENT\r\nDTSTART:20261220T090000Z\r\n'
                                 b'DTEND:20261220T094500Z\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n')

        with HTTPServer(('127.0.0.1',0),Handler) as server:
            threading.Thread(target=server.handle_request, daemon=True).start()
            minutes, plans = gym.fetch(f'http://127.0.0.1:{server.server_port}/api/calendar/ogt_fixture.ics')
            self.assertEqual(sum(minutes.values()),45)
            self.assertEqual(plans,{'2026-12-21':['Strength']})
        with self.assertRaises(ValueError):
            gym.fetch('https://example.org/api/other')
        with self.assertRaises(ValueError):
            gym.parse('<html>Sign in</html>')


class StudyDeckTest(unittest.TestCase):
    def test_deck_routing(self):
        from model import StudyBook, decks, next_deck
        with TemporaryDirectory() as temp:
            root = Path(temp)
            folder = root/'python-fullstack'
            folder.mkdir()
            main = root/'asura-study.md'
            main.write_text('## Topics\n- [ ] Original\n## DSA\n- [ ] Shared\n## Study sessions\n')
            first = folder/'01-one.md'
            second = folder/'02-two.md'
            first.write_text('## Topics\n- [ ] First · Prompt · Answer\n')
            second.write_text('## Topics\n- [ ] Second\n')
            (folder/'review.md').write_text('## Topics\n- [ ] Ignore')
            self.assertEqual(decks(main),[first,second,None])
            original = main.read_text()
            StudyBook(first,main).toggle('Topics',0)
            self.assertEqual(main.read_text(),original)
            self.assertEqual(next_deck(decks(main),0),1)
            StudyBook(second,main).toggle('DSA',0)
            self.assertTrue(StudyBook(first,main).rows['DSA'][0]['done'])
            self.assertFalse(StudyBook(None,main).rows['Topics'][0]['done'])
            StudyBook(second,main).toggle('Topics',0)
            self.assertEqual(next_deck(decks(main),1),1)
            StudyBook(first,main).toggle('Topics',0)
            self.assertEqual(next_deck(decks(main),1),0)


class StudySetupTest(unittest.TestCase):
    def test_optional_vault_location(self):
        from model import vault_path
        with TemporaryDirectory() as temp:
            home = Path(temp)
            self.assertEqual(vault_path(home), home/'Documents/Brain')
            cfg = home/'.config/asura-study/vault'
            cfg.parent.mkdir(parents=True)
            cfg.write_text(str(home/'Study Notes')+'\n')
            self.assertEqual(vault_path(home), home/'Study Notes')

    def test_sample_notes(self):
        from model import StudyBook
        docs = Path(__file__).resolve().parents[1]/'study/examples'
        sample = StudyBook(docs/'01-web-basics.md',docs/'asura-study.md')
        for group in ('Topics','DSA'):
            self.assertEqual(len(sample.rows[group]),3)
            self.assertTrue(all(not r['done'] and r['fields'][0] for r in sample.rows[group]))
