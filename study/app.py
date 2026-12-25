#!/usr/bin/python3 -B
import datetime as dt
import math
import os
import re
import stat
import subprocess
import tempfile
import threading
import time
from pathlib import Path

import gi
gi.require_version('Gtk', '4.0')
gi.require_version('Gdk', '4.0')
from gi.repository import Gdk, Gio, GLib, Gtk, Pango
import gym
from model import NOTE, Notebook, StudyBook, GROUPS, advance, decks, next_deck
from urllib.parse import quote

# Directory containing this script (study/) and palette used by Cairo charts/diagrams.
ROOT = Path(__file__).resolve().parent
COLORS = ['#8fd29d','#f19c67','#c495e8','#86b2fa']


# Save the selected deck filename atomically inside a verified, private (0700) state directory.
def save_deck_preference(target, name):
    target = Path(target)
    state_dir = target.parent
    # Refuse symlinks anywhere along the directory chain or on the target file itself.
    for path in (state_dir, *state_dir.parents):
        if os.path.islink(path):
            raise ValueError('Study preference path must not contain symlinks.')
    if os.path.islink(target):
        raise ValueError('Study preference target must not be a symlink.')
    try:
        state_dir.mkdir(mode=0o700, parents=True, exist_ok=True)
        state_stat = os.lstat(state_dir)
    except OSError as exc:
        raise ValueError('Study preference directory is unavailable.') from exc
    if not stat.S_ISDIR(state_stat.st_mode):
        raise ValueError('Study preference path is not a real directory.')
    if state_stat.st_uid != os.geteuid():
        raise ValueError('Study preference directory is not owned by the current user.')
    # Tighten an existing directory to owner-only access (rwx------).
    os.chmod(state_dir, 0o700)
    state_dir = state_dir.resolve(strict=True)
    target = state_dir/target.name
    if os.path.islink(target):
        raise ValueError('Study preference target must not be a symlink.')

    # Write via a 0600 temp file, fsync to disk, and replace atomically so readers never see partial data.
    tmp_path = None
    fd = None
    try:
        fd, tmp_name = tempfile.mkstemp(dir=state_dir, prefix='.deck.')
        tmp_path = Path(tmp_name)
        os.fchmod(fd, 0o600)
        with os.fdopen(fd, 'w') as f:
            fd = None
            f.write(str(name))
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp_path, target)
        tmp_path = None
    finally:
        if fd is not None:
            os.close(fd)
        if tmp_path is not None:
            tmp_path.unlink(missing_ok=True)


# --- Small GTK 4 widget helpers ---

# Apply one or more space-separated CSS classes from style.css.
def styled(widget, classes):
    for name in classes.split():
        widget.add_css_class(name)
    return widget


# Build a horizontal or vertical Gtk.Box and append all children.
def box(*children, vertical=False, gap=6, css=''):
    b = styled(Gtk.Box(orientation=Gtk.Orientation.VERTICAL if vertical else Gtk.Orientation.HORIZONTAL,
                       spacing=gap), css)
    for child in children:
        b.append(child)
    return b


# Create a left-aligned Gtk.Label; when expand=True, ellipsize instead of stretching the layout.
def label(text, css='', expand=False):
    w = styled(Gtk.Label(label=text, xalign=0, hexpand=expand), css)
    if expand:
        w.set_ellipsize(Pango.EllipsizeMode.END)
        w.set_width_chars(1)
    return w


# Create a vertically centered Gtk.Button wired to a zero-arg callback.
def button(text, fn, css='', tip=''):
    b = styled(Gtk.Button(label=text, valign=Gtk.Align.CENTER), css)
    b.connect('clicked',lambda *_:fn())
    if tip:
        b.set_tooltip_text(tip)
    return b


# Remove all child widgets from a GTK 4 container before re-rendering.
def clear(parent):
    while child := parent.get_first_child():
        parent.remove(child)


# Convert "#rrggbb" hex color into normalized (0..1) RGB for Cairo.
def ink(ctx, hexcode):
    ctx.set_source_rgb(*(int(hexcode[i:i+2],16)/255 for i in (1,3,5)))


# Main GTK 4 application window for flashcards, DSA queue, study timer, and openGym stats.
class Study(Gtk.Application):
    def __init__(self):
        super().__init__(application_id='io.asura.Study')
        # Active row index per group ('Topics' and 'DSA').
        self.active = {}
        self.choices = decks()
        self.pref = Path.home()/'.local/state/asura-study/deck'
        self.deck_index = 0
        # Restore the last selected deck if it still exists in the discovered list.
        if self.pref.is_file():
            saved = self.pref.read_text().strip()
            self.deck_index = next((i for i,d in enumerate(self.choices) if (d or NOTE).name==saved),0)
        self.flipped = False
        # Monotonic start timestamp while the study timer is running (None when stopped).
        self.started = None
        self.close_dialog = None
        self.gym_minutes = {}
        self.plans = {}
        self.syncing = False
        self.note = None
        self.gym_status = 'Connect openGym'
        self.day = dt.date.today()

    # Build the borderless window, load CSS, render initial data, and start periodic timers.
    def do_activate(self):
        if self.get_active_window():
            self.get_active_window().present()
            return
        css = Gtk.CssProvider()
        css.load_from_path(str(ROOT/'style.css'))
        Gtk.StyleContext.add_provider_for_display(Gdk.Display.get_default(),css,800)
        self.win = Gtk.ApplicationWindow(application=self,title='Asura Study',resizable=False,decorated=False)
        self.win.set_default_size(904,564)
        self.win.connect('close-request', self.closing)
        self.info = label('ASURA     /     STUDY', 'head', True)
        # WindowHandle makes the top header bar draggable even without window decorations.
        handle = Gtk.WindowHandle()
        terms = {'sql':'SQL', 'ui':'UI', 'http':'HTTP', 'javascript':'JavaScript', 'and':'and'}
        names = [' '.join(terms.get(word,word.title()) for word in p.stem.split('-'))
                 if p else 'My original topics' for p in self.choices]
        self.picker = Gtk.DropDown.new_from_strings(names)
        self.picker.set_selected(self.deck_index)
        self.picker.set_tooltip_text('Switch study deck')
        self.picker.connect('notify::selected',self.change_deck)
        handle.set_child(box(self.info,self.picker,button('Edit in Obsidian', self.obsidian),
                             button('×',self.win.close,tip='Close widget')))
        self.topics = box(vertical=True,css='panel')
        self.problems = box(vertical=True,css='panel')
        self.card = box(vertical=True,css='panel',gap=9)
        self.card.set_vexpand(True)
        self.timer = button('Start study',self.study,'warm')
        self.link = button('openGym',self.connect_gym)
        self.chart = Gtk.DrawingArea(content_height=132,vexpand=True)
        self.chart.set_draw_func(self.draw)
        self.status = label('', 'small', True)
        routine = box(box(label('DAILY ROUTINE','head',True),self.timer,self.link),self.chart,
                      self.status,vertical=True,css='panel')
        left = box(self.topics,self.card,vertical=True,gap=10)
        right = box(self.problems,routine,vertical=True,gap=10)
        columns = box(left,right,gap=10)
        columns.set_homogeneous(True)
        main = box(handle,columns,vertical=True,gap=8)
        for side in ('top','bottom','start','end'):
            getattr(main,'set_margin_'+side)(10)
        self.win.set_child(main)
        self.refresh()
        self.win.present()
        self.sync()
        # Tick UI every 1 s (file reload + timer + midnight rollover) and sync openGym every 5 min.
        GLib.timeout_add_seconds(1,self.tick)
        GLib.timeout_add_seconds(300,self.sync)

    # Open the active deck (or `path`) inside Obsidian using its obsidian:// URI handler.
    def obsidian(self, path=None):
        note = path or self.choices[self.deck_index] or NOTE
        target = quote(str(note.resolve()), safe='')
        Gio.AppInfo.launch_default_for_uri('obsidian://open?path='+target,None)

    # Handle deck dropdown selection, persist choice atomically, and reset to the first topic.
    def change_deck(self,picker,*_):
        self.deck_index = picker.get_selected()
        save_deck_preference(self.pref,(self.choices[self.deck_index] or NOTE).name)
        self.active['Topics'] = 0
        self.refresh()

    # Window close hook: save a running study session first; block close with retry/discard if saving fails.
    def closing(self,*args):
        if self.started is None:
            return False
        if self.finish_session():
            return False
        self.show_close_dialog()
        return True

    # Stop the timer and record whole elapsed minutes into the base study note.
    def finish_session(self):
        if self.started is None:
            return True
        minutes = int((time.monotonic()-self.started)//60)
        if minutes:
            try:
                Notebook().record(minutes)
            except (OSError,ValueError):
                self.info.set_label('Could not save timer. Check the study note and try again.')
                return False
        self.started = None
        self.timer.set_label('Start study')
        self.refresh()
        return True

    def dismiss_close_dialog(self):
        dialog = getattr(self,'close_dialog',None)
        self.close_dialog = None
        if dialog is not None:
            dialog.close()

    def discard_close(self):
        self.dismiss_close_dialog()
        self.started = None
        self.timer.set_label('Start study')
        self.win.close()

    def retry_close(self,status=None):
        if self.finish_session():
            self.dismiss_close_dialog()
            self.win.close()
        elif status is not None:
            status.set_label('Still could not save. Check the study note, then retry or discard.')

    # Modal fallback dialog shown only if saving the running session fails during window close.
    def show_close_dialog(self):
        existing = getattr(self,'close_dialog',None)
        if existing is not None:
            existing.present()
            return
        dialog = Gtk.Window(transient_for=self.win,title='Unsaved study session',modal=True,resizable=False)
        self.close_dialog = dialog
        dialog.connect('close-request',self._close_dialog_closed)
        status = label('Could not save your study session. Check the study note, then retry or discard.','small')
        status.set_wrap(True)
        status.set_max_width_chars(48)
        retry = lambda: self.retry_close(status)
        dialog.set_child(box(label('Unsaved session','title'),status,
            box(button('Keep editing',dialog.close),label('',expand=True),
                button('Discard and close',self.discard_close),
                button('Retry and close',retry,'primary')),
            vertical=True,css='panel',gap=10))
        dialog.present()

    def _close_dialog_closed(self,*args):
        self.close_dialog = None
        return False

    # 1-second heartbeat: watch for external Obsidian edits, update stopwatch text, handle midnight rollover.
    def tick(self):
        self.refresh()
        if self.started is not None:
            seconds = int(time.monotonic()-self.started)
            self.timer.set_label(f'Stop  {seconds//60:02}:{seconds%60:02}')
        if self.day != dt.date.today():
            self.day = dt.date.today()
            self.chart.queue_draw()
            self.render()
        self.update_status()
        return True

    def study(self):
        if self.started is None:
            self.started = time.monotonic()
            self.timer.set_label('Stop  00:00')
        else:
            self.finish_session()

    # Reload Markdown notes from disk; auto-advance deck when the final topic is completed.
    def refresh(self):
        try:
            note = StudyBook(self.choices[self.deck_index])
        except (OSError,ValueError):
            self.info.set_label('Study note unavailable. Check projects/asura-study.md')
            return
        # Skip re-rendering if neither the deck file nor the base note changed.
        if self.note and self.note.source == note.source:
            return
        switched = self.note and self.note.cards.path != note.cards.path
        # When the last remaining topic in a numbered deck gets checked off, jump to the next open deck.
        if (self.note and not switched and self.choices[self.deck_index] and
                advance(self.note.rows['Topics']) >= 0 and note.rows['Topics'] and
                advance(note.rows['Topics']) < 0):
            try:
                target = next_deck(self.choices,self.deck_index)
            except (OSError,ValueError):
                target = self.deck_index
            if target != self.deck_index:
                self.picker.set_selected(target)
                return
        # Keep selection steady on external edits; advance past newly completed items.
        for name,rows in note.rows.items():
            start = self.active.get(name,0)
            old = self.note.rows[name] if self.note and not (name=='Topics' and switched) else []
            if 0 <= start < len(old) and start < len(rows) and old[start]['title']==rows[start]['title']:
                if rows[start]['done'] and not old[start]['done']:
                    start += 1
                elif rows[start]['done'] and old[start]['done']:
                    continue
            else:
                start = 0
            self.active[name] = advance(rows,start)
        self.note = note
        self.flipped = False
        self.render()

    # Toggle a checkbox in Markdown and immediately reload the UI.
    def toggle(self,group,i):
        was_done = self.note.rows[group][i]['done']
        try:
            self.note.toggle(group,i)
        except (OSError,ValueError):
            self.refresh()
            self.info.set_label('Note changed or unavailable. Try that checkbox again.')
            return
        # Completing advances in refresh(); reopening returns to the reopened row.
        if was_done:
            self.active[group] = i
        self.refresh()

    def select(self,group,i):
        self.active[group] = i
        self.flipped = False
        self.render()

    # Render one clickable checklist row (checkbox button + ellipsized title button).
    def task(self,group,i,row):
        check = button('☑' if row['done'] else '☐',lambda:self.toggle(group,i),'check',
                       ('Reopen ' if row['done'] else 'Complete ')+row['title'])
        title = button(row['title'],lambda:self.select(group,i),'title',row['title'])
        title.set_hexpand(True)
        text = title.get_child()
        text.set_xalign(0)
        text.set_ellipsize(Pango.EllipsizeMode.END)
        text.set_width_chars(1)
        styles = 'task'+(' done' if row['done'] else '')+(' selected' if i==self.active[group] else '')
        return box(check,title,gap=5,css=styles)

    # Rebuild the Topics and DSA panels in two balanced scrollable columns.
    def render(self):
        if not self.note:
            return
        self.info.set_label('ASURA    /    STUDY     •     '+self.day.strftime('%a, %d %b').upper())
        for group,panel in zip(GROUPS,[self.topics,self.problems]):
            clear(panel)
            rows = self.note.rows[group]
            n = sum(r['done'] for r in rows)
            dsa = group=='DSA'
            head = box(label('DAILY DSA' if dsa else 'TOPICS TO LEARN','head',True))
            if dsa:
                head.append(button('Edit',lambda:self.obsidian(NOTE),tip='Edit DSA and study sessions'))
                head.append(label(f'{self.note.streak()} day streak','count'))
            head.append(label(f'{n}/{len(rows)} '+('solved' if dsa else 'done'),'count'))
            panel.append(head)
            idx = self.active[group]
            row = rows[idx] if idx>=0 else None
            if dsa:
                self.hero(row)
            else:
                self.flash(row)
            grid = Gtk.Grid(column_homogeneous=True,column_spacing=7,row_spacing=2)
            split = max(5,math.ceil(len(rows)/2))
            for i,item in enumerate(rows):
                grid.attach(self.task(group,i,item),i//split,i%split,1,1)
            scroll = Gtk.ScrolledWindow(min_content_height=160,hscrollbar_policy=Gtk.PolicyType.NEVER)
            scroll.set_child(grid)
            panel.append(scroll)
            if idx >= 0 and split > 5:
                GLib.idle_add(self.reveal,scroll,idx%split,split)
        self.chart.queue_draw()
        self.update_status()

    # Scroll the active row into view once GTK finishes allocating the grid height.
    def reveal(self,scroll,index,length):
        adj = scroll.get_vadjustment()
        adj.set_value(max(0,(index-2)*adj.get_upper()/length))
        return False

    # Featured card for the currently selected DSA problem + "Open in Neovim" action.
    def hero(self,row):
        if not row:
            self.problems.append(label('All caught up  ✓' if self.note.rows['DSA'] else 'Add a problem in Obsidian','green'))
            return
        num,level,topic = row['fields']
        desc = '  ·  '.join(x for x in ['#'+num if num else '',level,topic] if x)
        details = label(desc or 'Practice problem','small '+('hard' if level=='Hard' else 'warm'),True)
        details.set_tooltip_text(desc)
        self.problems.append(box(box(label(row['title'],'title',True),details,vertical=True,gap=3),
                                 button('Open in Neovim',lambda:self.edit(row),'primary'),css='hero'))

    # Open (or create) a slugged Python solution file under ~/Work/asura-study-solutions in Neovim.
    def edit(self,row):
        num = row['fields'][0]
        slug = re.sub('[^a-z0-9]+','-',row['title'].lower()).strip('-')[:70] or str(row['line'])
        path = Path.home()/'Work/asura-study-solutions'
        path.mkdir(exist_ok=True)
        file = path/((num+'-' if num.isdigit() else '')+slug+'.py')
        subprocess.Popen(['omarchy-launch-tui','nvim','--',str(file)])

    def flip(self):
        self.flipped = not self.flipped
        i = self.active['Topics']
        if i >= 0:
            self.flash(self.note.rows['Topics'][i])

    # Render the active topic flashcard (front = question/recall, back = answer).
    def flash(self,row):
        clear(self.card)
        if not row:
            self.card.append(label('Topics complete  ✓' if self.note.rows['Topics'] else 'Add a topic in Obsidian','title'))
            self.card.append(label('Select a topic to review it.','small'))
            return
        i = self.active['Topics']
        q,a,_ = row['fields']
        self.card.append(box(label('TOPIC FLASHCARD    /    '+str(i+1).zfill(2),'head',True),
                             label('Answer' if self.flipped else 'Recall','count')))
        self.card.append(label(row['title'],'title',True))
        area = Gtk.DrawingArea(content_height=45)
        area.set_draw_func(self.diagram,row['title'])
        self.card.append(area)
        body = label((a or 'Add an answer in Obsidian.') if self.flipped else (q or 'Explain this topic in your own words.'),'body')
        body.set_wrap(True)
        body.set_wrap_mode(Pango.WrapMode.WORD_CHAR)
        body.set_max_width_chars(44)
        scroll = Gtk.ScrolledWindow(min_content_height=82,vexpand=True,hscrollbar_policy=Gtk.PolicyType.NEVER)
        scroll.set_child(body)
        self.card.append(scroll)
        self.card.append(box(button('Flip card  ↻',self.flip,'flip'),label('',expand=True),
                             button('Reopen' if row['done'] else 'Mark learned  ✓',lambda:self.toggle('Topics',i),'primary')))

    # Draw a 3-node rounded-pill mental-model diagram via Cairo for the active topic/deck.
    def diagram(self,area,c,w,h,title):
        paths = {
            'Token Bucket Rate Limiter':('Refill','Bucket','Allow / 429'),
            'LangGraph Agents':('State','Interrupt','Resume'),
            'RAG Reranking':('Retrieve','Rerank','Context'),
            'MCP Tool Calling':('Schema','Validate','Invoke'),
            'Consistent Hashing':('Key','Ring','Node'),
            'Postgres Indexing':('Query','Index','Rows'),
            'Docker Multi-Stage Builds':('Build','Copy','Run'),
            'Redis Caching':('Cache miss','Read DB','Set TTL'),
            'Asyncio Loop':('Ready','Await','Resume'),
            'gRPC vs REST':('Client','Contract','Service')}
        path = self.choices[self.deck_index]
        flow = {
            '01':('Input','Loop','Result'), '02':('Call','Scope','Return'),
            '03':('Arrange','Act','Assert'), '04':('Pattern','Invariant','Cost'),
            '05':('Request','Policy','Response'), '06':('Route','Service','Storage'),
            '07':('Rows','Query','Result'), '08':('Event','Queue','Callback'),
            '09':('Props','State','Render'), '10':('Route','Handler','Database'),
            '11':('Build','Deploy','Measure'), '12':('Client','Sync','Server')
        }
        nodes = paths.get(title,flow.get(path.name[:2] if path else '',('Recall','Explain','Review')))
        c.set_font_size(12)
        for i,name in enumerate(nodes):
            x,y = w*(i+.5)/3,h/2
            ink(c,COLORS[[3,1,0][i]])
            c.set_line_width(1.3)
            c.new_sub_path()
            for j,(dx,dy) in enumerate([(39,7),(-39,7),(-39,-7),(39,-7)]):
                c.arc(x+dx,y+dy,11,j*math.pi/2,(j+1)*math.pi/2)
            c.close_path()
            c.stroke()
            c.move_to(x-c.text_extents(name).width/2,y+4)
            c.show_text(name)
            if i<2:
                c.move_to(x+56,y)
                c.line_to(x+w/3-56,y)
                c.rel_line_to(-5,-4)
                c.rel_move_to(5,4)
                c.rel_line_to(-5,4)
                c.stroke()

    # Draw today's Study/Gym semicircle arcs and the 7-day comparison bar chart with Cairo.
    def draw(self,area,c,w,h):
        if not self.note:
            return
        today = str(self.day)
        study = self.note.minutes.get(today,0)
        workout = self.gym_minutes.get(today,0)
        c.set_font_size(12)
        y = 57
        c.set_line_width(7)
        c.set_line_cap(1)
        # Top half: dual progress arcs (Study goal 180 min, Gym goal 60 min).
        for i,(name,mins,goal) in enumerate([('Study',study,180),('Gym',workout,60)]):
            start = math.pi+i*math.pi/2+.07
            ink(c,'#38393e')
            c.new_path()
            c.arc(w/2,y,49,start,start+1.43)
            c.stroke()
            ink(c,COLORS[i])
            if mins:
                c.arc(w/2,y,49,start,start+1.43*min(1,mins/goal))
                c.stroke()
            x = 15 if i==0 else w-111
            c.move_to(x,28)
            c.show_text(name)
            ink(c,'#ddd9d7')
            c.move_to(x,48)
            c.show_text(f'{mins} / {goal} min')
        ink(c,'#c5c3c4')
        c.move_to(w/2-20,52)
        c.show_text('Today')
        # Bottom half: trailing 7-day paired bar chart scaled to peak minutes (min 60).
        days = [str(self.day-dt.timedelta(days=n)) for n in range(6,-1,-1)]
        peak = max([60]+[s.get(d,0) for d in days for s in (self.note.minutes,self.gym_minutes)])
        c.set_font_size(11)
        ink(c,"#333538")
        c.set_line_width(1)
        for fraction in (0,.5,1):
            y = h-22-(h-98)*fraction
            c.move_to(1,y)
            c.line_to(w-1,y)
            c.stroke()
        for i,d in enumerate(days):
            x = (i+.5)*w/7
            for j,series in enumerate([self.note.minutes,self.gym_minutes]):
                bar = (h-98)*series.get(d,0)/peak
                ink(c,COLORS[j] if bar else '#45464b')
                c.rectangle(x-10+j*12,h-22,8,-max(bar,2))
                c.fill()
            ink(c,'#f3b393' if i==6 else '#a9aaae')
            c.move_to(x-11,h-4)
            c.show_text(dt.date.fromisoformat(d).strftime('%a'))

    # Refresh the bottom status line with current clock and openGym state/plans.
    def update_status(self):
        plans = self.plans.get(str(self.day),[])
        msg = ('Planned  ·  '+', '.join(plans)) if plans else self.gym_status
        if self.syncing:
            msg = "Checking openGym…"
        elif "failed" in self.gym_status:
            msg = self.gym_status
        self.status.set_label(dt.datetime.now().strftime('%H:%M')+'    /    '+msg)
        self.status.set_tooltip_text(self.gym_status)
        self.link.set_sensitive(not self.syncing)

    # Modal dialog to enter or disconnect the private openGym calendar feed URL.
    def connect_gym(self):
        dialog = Gtk.Window(transient_for=self.win,title='openGym',modal=True,resizable=False)
        entry = Gtk.PasswordEntry(placeholder_text='Private calendar URL',show_peek_icon=False)
        def submit(clear=False):
            value = entry.get_text().strip()
            if self.syncing or (not clear and not value):
                return
            entry.set_text('')
            dialog.close()
            self.sync(value,clear)
        entry.connect('activate',lambda *_:submit())
        dialog.set_child(box(label('Connect openGym','title'),
            label('1. Pair your phone with your openGym server under Account.'),
            label('2. Go to Settings → Integrations → Calendar feed.'),
            label('3. Enable finished workouts and paste the private link here.'),
            label('Use HTTPS or a local server on this PC. Saved in your keyring.','small'),
            entry,box(button('Disconnect',lambda:submit(True)),label('',expand=True),
                      button('Cancel',dialog.close),button('Connect',submit,'primary')),
            vertical=True,css='panel',gap=10))
        dialog.present()

    # Fetch openGym workouts on a background thread so network I/O never freezes GTK.
    def sync(self,link=None,clear=False):
        if self.syncing:
            return True
        self.syncing = True
        self.update_status()
        def worker():
            try:
                if clear:
                    gym.secret('clear')
                    result = ({},{},'openGym disconnected')
                else:
                    url = link or gym.secret('lookup')
                    if url:
                        minutes, plans = gym.fetch(url)
                        if link:
                            gym.secret('store',link)
                        result = (minutes, plans, 'openGym synced at '+dt.datetime.now().strftime('%H:%M'))
                    else:
                        result = ({},{},'Connect openGym for workouts')
            except Exception:
                result = (None,None,'openGym sync failed. Check the feed, server and keyring.')
            # Marshal results back onto the GTK main thread before touching any widgets.
            GLib.idle_add(self.synced,*result)
        threading.Thread(target=worker,daemon=True).start()
        return True

    # Apply sync results on the GTK main loop and redraw the routine chart.
    def synced(self,minutes,plans,status):
        self.syncing = False
        if minutes is not None:
            self.gym_minutes,self.plans = minutes,plans
        self.gym_status = status
        self.update_status()
        self.chart.queue_draw()
        return False


if __name__ == '__main__':
    # Default new files/dirs created by this process to owner-only permissions.
    os.umask(0o077)
    Study().run()
