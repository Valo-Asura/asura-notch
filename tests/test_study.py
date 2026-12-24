import datetime as dt
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import threading
import time
import unittest
from unittest import mock

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'study'))
from model import Notebook, StudyBook, advance, decks, next_deck
import app as study_app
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


class FakeLabel:
    def __init__(self,text=''):
        self.text = text
        self.tooltip = ''
    def set_label(self,text):
        self.text = text
    def get_label(self):
        return self.text
    def set_tooltip_text(self,text):
        self.tooltip = text


class FakeWindow:
    def __init__(self):
        self.closed = 0
    def close(self):
        self.closed += 1


class FakePicker:
    def __init__(self,study):
        self.study = study
        self.selected = study.deck_index
    def get_selected(self):
        return self.selected
    def set_selected(self,index):
        self.selected = index
        self.study.change_deck(self)


class GymKeyringTest(unittest.TestCase):
    def test_keyring_commands_are_mocked(self):
        ok = mock.Mock(returncode=0,stdout='  https://example.org/api/calendar/ogt_demo.ics\n')
        with mock.patch.object(gym.subprocess,'run',return_value=ok) as run:
            self.assertEqual(gym.secret('lookup'),'https://example.org/api/calendar/ogt_demo.ics')
            cmd = run.call_args.args[0]
            self.assertEqual(cmd,['/usr/bin/secret-tool','lookup']+gym.KEY)
            self.assertEqual(run.call_args.kwargs['input'],'')
            self.assertEqual(gym.secret('store','https://example.org/api/calendar/ogt_demo.ics'),
                             'https://example.org/api/calendar/ogt_demo.ics')
            cmd = run.call_args.args[0]
            self.assertEqual(cmd[:2],['/usr/bin/secret-tool','store'])
        failed = mock.Mock(returncode=1,stdout='')
        with mock.patch.object(gym.subprocess,'run',return_value=failed):
            self.assertEqual(gym.secret('lookup'),'')
            with self.assertRaises(ValueError):
                gym.secret('clear')
            with self.assertRaises(ValueError):
                gym.secret('store','https://example.org/api/calendar/ogt_demo.ics')


class FakeLink:
    def __init__(self):
        self.sensitive = True
    def set_sensitive(self,value):
        self.sensitive = value


class FakeChart:
    def __init__(self):
        self.drawn = 0
    def queue_draw(self):
        self.drawn += 1


class StudyAppTest(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.pref = self.root/'state/deck'
        self.main = self.root/'asura-study.md'
        self.main.write_text('## Topics\n- [ ] Original\n## DSA\n- [ ] Shared\n## Study sessions\n')
        folder = self.root/'python-fullstack'
        folder.mkdir()
        self.first = folder/'01-one.md'
        self.first.write_text('## Topics\n- [ ] One · Q · A\n- [ ] Two\n')
        self.second = folder/'02-two.md'
        self.second.write_text('## Topics\n- [ ] Three\n')
        patches = [
            mock.patch.object(study_app,'NOTE',self.main),
            mock.patch.object(study_app,'Notebook',lambda *a,**k: Notebook(self.main)),
            mock.patch.object(study_app,'StudyBook',lambda deck=None: StudyBook(deck,self.main)),
        ]
        for patch in patches:
            patch.start()
            self.addCleanup(patch.stop)

    def make_study(self):
        study = study_app.Study.__new__(study_app.Study)
        study.active = {}
        study.choices = [self.first,self.second,None]
        study.pref = self.pref
        study.deck_index = 0
        study.flipped = False
        study.started = None
        study.note = None
        study.close_dialog = None
        study.info = FakeLabel()
        study.timer = FakeLabel('Start study')
        study.status = FakeLabel()
        study.link = FakeLink()
        study.chart = FakeChart()
        study.gym_minutes = {}
        study.plans = {}
        study.syncing = False
        study.gym_status = 'Connect openGym'
        study.day = dt.date.today()
        study.picker = FakePicker(study)
        study.win = FakeWindow()
        study.render = lambda: None
        study.refresh()
        return study

    def test_toggle_advances_and_reopens_completed_row(self):
        study = self.make_study()
        study.toggle('Topics',0)
        self.assertTrue(Notebook(self.first).rows['Topics'][0]['done'])
        self.assertEqual(study.active['Topics'],1)
        study.toggle('Topics',0)
        self.assertFalse(Notebook(self.first).rows['Topics'][0]['done'])
        self.assertEqual(study.active['Topics'],0)

    def test_toggle_preserves_automatic_deck_advance(self):
        study = self.make_study()
        study.toggle('Topics',0)
        study.toggle('Topics',1)
        self.assertEqual(study.deck_index,1)
        self.assertEqual(study.active['Topics'],0)
        self.assertEqual(study.note.rows['Topics'][0]['title'],'Three')
        self.assertEqual(self.pref.read_text(),'02-two.md')
        self.assertFalse(Notebook(self.main).rows['DSA'][0]['done'])

    def test_toggle_reopens_row_in_completed_deck(self):
        study = self.make_study()
        study.toggle('Topics',0)
        study.toggle('Topics',1)
        study.picker.set_selected(0)
        self.assertEqual(study.active['Topics'],-1)
        study.toggle('Topics',0)
        self.assertFalse(Notebook(self.first).rows['Topics'][0]['done'])
        self.assertEqual(study.active['Topics'],0)

    def test_sync_uses_mocked_keyring_without_side_effects(self):
        study = self.make_study()
        with mock.patch.object(study_app.gym,'secret',return_value='') as secret, \
             mock.patch.object(study_app.gym,'fetch') as fetch, \
             mock.patch.object(study_app.GLib,'idle_add',side_effect=lambda fn,*a: fn(*a)):
            self.assertTrue(study.sync())
            for _ in range(200):
                if not study.syncing:
                    break
                time.sleep(0.005)
        secret.assert_called_once_with('lookup')
        fetch.assert_not_called()
        self.assertFalse(study.syncing)
        self.assertEqual(study.gym_minutes,{})
        self.assertEqual(study.plans,{})
        self.assertEqual(study.gym_status,'Connect openGym for workouts')
        self.assertTrue(study.link.sensitive)
        self.assertGreater(study.chart.drawn,0)

    def test_closing_failure_blocks_once_and_keeps_session(self):
        study = self.make_study()
        study.started = time.monotonic()-125
        self.main.write_text('# No sessions\n## Topics\n- [ ] A\n')
        shown = []
        study.show_close_dialog = lambda: shown.append(True)
        self.assertTrue(study.closing())
        self.assertEqual(shown,[True])
        self.assertIsNotNone(study.started)
        self.assertIn('Could not save',study.info.text)
        self.assertEqual(study.win.closed,0)
        study.dismiss_close_dialog()
        self.assertIsNotNone(study.started)

    def test_retry_close_saves_and_closes_after_note_is_fixed(self):
        study = self.make_study()
        study.started = time.monotonic()-125
        self.main.write_text('# No sessions\n## Topics\n- [ ] A\n')
        study.show_close_dialog = lambda: None
        self.assertTrue(study.closing())
        status = FakeLabel()
        study.retry_close(status)
        self.assertIn('Still could not save',status.text)
        self.assertIsNotNone(study.started)
        self.assertEqual(study.win.closed,0)
        self.main.write_text('# Asura Study\n## Topics\n- [ ] A\n## Study sessions\n')
        study.retry_close(status)
        self.assertIsNone(study.started)
        self.assertEqual(study.win.closed,1)
        self.assertEqual(study.timer.text,'Start study')
        self.assertIn(f'- {dt.date.today()} ',self.main.read_text())
        self.assertIn('· 2 min',self.main.read_text())

    def test_discard_close_drops_unsaved_session_and_closes(self):
        study = self.make_study()
        study.started = time.monotonic()-125
        self.main.write_text('# No sessions\n## Topics\n- [ ] A\n')
        before = self.main.read_text()
        study.show_close_dialog = lambda: None
        self.assertTrue(study.closing())
        study.discard_close()
        self.assertIsNone(study.started)
        self.assertEqual(study.timer.text,'Start study')
        self.assertEqual(study.win.closed,1)
        self.assertEqual(self.main.read_text(),before)

    def test_closing_without_elapsed_minutes_closes_normally(self):
        study = self.make_study()
        study.started = time.monotonic()
        before = self.main.read_text()
        self.assertFalse(study.closing())
        self.assertIsNone(study.started)
        self.assertEqual(study.timer.text,'Start study')
        self.assertEqual(study.win.closed,0)
        self.assertEqual(self.main.read_text(),before)
