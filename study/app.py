#!/usr/bin/python3 -B
import datetime as dt
import math
import os
import re
import subprocess
import threading
import time
from pathlib import Path

import gi
gi.require_version('Gtk', '4.0')
gi.require_version('Gdk', '4.0')
from gi.repository import Gdk, Gio, GLib, Gtk, Pango
import gym
from model import Notebook, GROUPS, advance

ROOT = Path(__file__).resolve().parent
COLORS = ['#8fd29d','#f19c67','#c495e8','#86b2fa']


def styled(widget, classes):
    for name in classes.split():
        widget.add_css_class(name)
    return widget


def box(*children, vertical=False, gap=6, css=''):
    b = styled(Gtk.Box(orientation=Gtk.Orientation.VERTICAL if vertical else Gtk.Orientation.HORIZONTAL,
                       spacing=gap), css)
    for child in children:
        b.append(child)
    return b


def label(text, css='', expand=False):
    w = styled(Gtk.Label(label=text, xalign=0, hexpand=expand), css)
    if expand:
        w.set_ellipsize(Pango.EllipsizeMode.END)
        w.set_width_chars(1)
    return w


def button(text, fn, css='', tip=''):
    b = styled(Gtk.Button(label=text, valign=Gtk.Align.CENTER), css)
    b.connect('clicked',lambda *_:fn())
    if tip:
        b.set_tooltip_text(tip)
    return b


def clear(parent):
    while child := parent.get_first_child():
        parent.remove(child)


def ink(ctx, hexcode):
    ctx.set_source_rgb(*(int(hexcode[i:i+2],16)/255 for i in (1,3,5)))


class Study(Gtk.Application):
    def __init__(self):
        super().__init__(application_id='io.asura.Study')
        self.active = {}
        self.flipped = False
        self.started = None
        self.gym_minutes = {}
        self.plans = {}
        self.syncing = False
        self.note = None
        self.gym_status = 'Connect openGym'
        self.day = dt.date.today()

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
        handle = Gtk.WindowHandle()
        handle.set_child(box(self.info, button('Edit in Obsidian', self.obsidian),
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
        GLib.timeout_add_seconds(1,self.tick)
        GLib.timeout_add_seconds(300,self.sync)

    def obsidian(self):
        Gio.AppInfo.launch_default_for_uri('obsidian://open?vault=Brain&file=projects%2Fasura-study.md',None)

    def closing(self,*args):
        if self.started:
            self.study()
        return bool(self.started)

    def tick(self):
        self.refresh()
        if self.started:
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
            minutes = int((time.monotonic()-self.started)//60)
            if minutes:
                try:
                    Notebook().record(minutes)
                except (OSError,ValueError):
                    self.info.set_label('Could not save timer. Check the study note and try again.')
                    return
            self.started = None
            self.timer.set_label('Start study')
            self.refresh()

    def refresh(self):
        try:
            note = Notebook()
        except (OSError,ValueError):
            self.info.set_label('Study note unavailable. Check projects/asura-study.md')
            return
        if self.note and self.note.source == note.source:
            return
        for name,rows in note.rows.items():
            start = self.active.get(name,0)
            old = self.note.rows[name] if self.note else []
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

    def toggle(self,group,i):
        try:
            self.note.toggle(group,i)
        except (OSError,ValueError):
            self.refresh()
            self.info.set_label('Note changed or unavailable. Try that checkbox again.')
            return
        if self.note.rows[group][i]['done']:
            self.active[group] = i
        self.refresh()

    def select(self,group,i):
        self.active[group] = i
        self.flipped = False
        self.render()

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

    def reveal(self,scroll,index,length):
        adj = scroll.get_vadjustment()
        adj.set_value(max(0,(index-2)*adj.get_upper()/length))
        return False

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
        area = Gtk.DrawingArea(content_height=63)
        area.set_draw_func(self.diagram,row['title'])
        self.card.append(area)
        body = label((a or 'Add an answer in Obsidian.') if self.flipped else (q or 'Explain this topic in your own words.'),'body')
        body.set_wrap(True)
        body.set_wrap_mode(Pango.WrapMode.WORD_CHAR)
        body.set_max_width_chars(44)
        scroll = Gtk.ScrolledWindow(min_content_height=64,vexpand=True,hscrollbar_policy=Gtk.PolicyType.NEVER)
        scroll.set_child(body)
        self.card.append(scroll)
        self.card.append(box(button('Flip card  ↻',self.flip,'flip'),label('',expand=True),
                             button('Reopen' if row['done'] else 'Mark learned  ✓',lambda:self.toggle('Topics',i),'primary')))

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
        nodes = paths.get(title,('Recall','Explain','Review'))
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
            GLib.idle_add(self.synced,*result)
        threading.Thread(target=worker,daemon=True).start()
        return True

    def synced(self,minutes,plans,status):
        self.syncing = False
        if minutes is not None:
            self.gym_minutes,self.plans = minutes,plans
        self.gym_status = status
        self.update_status()
        self.chart.queue_draw()
        return False


if __name__ == '__main__':
    os.umask(0o077)
    Study().run()
