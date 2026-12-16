#!/usr/bin/env python3
"""vncctl.py: drive a VNC server (RFB 3.8, no authentication, raw encoding) with mouse, keyboard and screenshots.

usage: vncctl.py [-p PORT] COMMAND ARGS... [COMMAND ARGS...]     (commands run in order over one connection)

  move X Y                 pointer to X Y
  click X Y                left click
  dclick X Y               double click
  rclick X Y               right click (button 3)
  down X Y / up X Y        press / release the left button at X Y
  drag X1 Y1 X2 Y2         press at 1, move in steps, release at 2
  rdrag / cdrag            same with the right button / with Command held
  dragshot X1 Y1 X2 Y2 OUT press, move, take a screenshot WITH THE BUTTON STILL DOWN (the drag preview), release (adragshot: with Option held)
  scroll X Y N             wheel: N > 0 up, N < 0 down, |N| notches
  key COMBO                one key or chord: n, Return, cmd+shift+n, cmd+BackSpace, Escape, F3, Up ...
  type TEXT                type characters (shifted ones with Shift)
  sleep SECONDS
  settle SECONDS           wiggle the pointer by 1 px for that long (keeps the guest's input queue moving)
  shot OUT.png             full-frame screenshot (1280x800)
  crop OUT.png X Y W H     screenshot of a region
  cmdclick X Y             click with Command held (also shiftclick, altclick, ctrlclick)

Modifier names in a chord: cmd, shift, ctrl, alt (opt), fn.  The key that pearOS sees as Command is
$VNC_CMD (default Super_L; try Super_L or Alt_L if Command shortcuts do not work).  The port is -p or $VNC_PORT (default 5909).
"""
import os, socket, struct, sys, time

KS = {  # X11 keysyms
    "Return": 0xff0d, "ret": 0xff0d, "Enter": 0xff0d, "Tab": 0xff09, "Escape": 0xff1b, "esc": 0xff1b, "BackSpace": 0xff08,
    "Delete": 0xffff, "Home": 0xff50, "Left": 0xff51, "Up": 0xff52, "Right": 0xff53, "Down": 0xff54, "Prior": 0xff55,
    "PageUp": 0xff55, "Next": 0xff56, "PageDown": 0xff56, "End": 0xff57, "space": 0x20,
    "Shift_L": 0xffe1, "Control_L": 0xffe3, "Alt_L": 0xffe9, "Meta_L": 0xffe7, "Super_L": 0xffeb, "Meta_R": 0xffe8,
    "Super_R": 0xffec, "Alt_R": 0xffea, "Caps_Lock": 0xffe5, "minus": 0x2d, "comma": 0x2c, "period": 0x2e, "slash": 0x2f,
    "equal": 0x3d, "plus": 0x2b, "grave": 0x60,
}
for i in range(1, 13): KS["F%d" % i] = 0xffbd + i
POSFILE = os.environ.get('VNC_POS', os.path.expanduser('~/.pear/tmp/vncctl.pos'))

SETTLE = float(os.environ.get('VNC_SETTLE', '1.0'))
SHOTSETTLE = float(os.environ.get('VNC_SHOTSETTLE', '1.2'))
KEY_HOLD = float(os.environ.get('VNC_KEYHOLD', '0.16'))   # a key pressed and released within one frame (9 FPS) is lost
DCLICK_HOLD = float(os.environ.get('VNC_DHOLD', '0.22'))   # two presses must be less than the window server's 0.5 s apart (WindowServer count_click): 0.04 + 0.22 + 0.04 + 0.05 s
CLICK_HOLD = float(os.environ.get('VNC_HOLD', '0.45'))
SHIFTED = '~!@#$%^&*()_+{}|:"<>?ABCDEFGHIJKLMNOPQRSTUVWXYZ'


def keysym(name):
    if name in KS: return KS[name]
    if len(name) == 1: return ord(name)
    raise SystemExit("unknown key " + name)


def _press_log():
    """CLICK_LOG=FILE: append the time (epoch seconds) of every button press: the latency of a click through the window server to a client is read against it (FINDER-E2E.md Run 9)"""
    f = os.environ.get("CLICK_LOG")
    if f:
        with open(f, "a") as o: o.write("%.3f\n" % time.time())


class VNC:
    def __init__(self, port):
        s = self.s = socket.create_connection(("127.0.0.1", port), 10); s.settimeout(30)
        self.rd(12); s.sendall(b"RFB 003.008\n"); n = self.rd(1)[0]; self.rd(n); s.sendall(b"\x01")
        assert self.rd(4) == b"\0\0\0\0"; s.sendall(b"\x01")
        self.w, self.h = struct.unpack(">HH", self.rd(4)); self.rd(16); self.rd(struct.unpack(">I", self.rd(4))[0])
        s.sendall(struct.pack(">BxxxBBBBHHHBBBxxx", 0, 32, 24, 0, 1, 255, 255, 255, 16, 8, 0))
        s.sendall(struct.pack(">BxHi", 2, 1, 0))
        self.x = self.y = 0; self.mask = 0
        try: self.x, self.y = [int(t) for t in open(POSFILE).read().split()]
        except Exception: self.x, self.y = 640, 400
        self.cmd = keysym(os.environ.get("VNC_CMD", "Super_L"))

    def rd(self, n):
        b = b""
        while len(b) < n:
            d = self.s.recv(n - len(b))
            if not d: raise SystemExit("vnc closed")
            b += d
        return b

    def pointer(self, x, y, mask=None):
        if mask is not None: self.mask = mask
        self.x, self.y = int(x), int(y)
        self.s.sendall(struct.pack(">BBHH", 5, self.mask, self.x, self.y)); time.sleep(0.04)
        try: open(POSFILE, "w").write("%d %d" % (self.x, self.y))
        except Exception: pass

    def settle(self, secs=None):
        # The guest only handles input promptly while events keep arriving (a lone press/release or key can sit for
        # 4-6 s in the VM): keep the pointer wiggling by one pixel for a while after every action.
        end = time.time() + (SETTLE if secs is None else secs); x, y, i = self.x, self.y, 0
        while time.time() < end:
            i += 1; self.pointer(x + (i & 1), y, 0); time.sleep(0.06)
        self.pointer(x, y, 0)

    def keyev(self, sym, down):
        self.s.sendall(struct.pack(">BBxxI", 4, 1 if down else 0, sym)); time.sleep(0.04)

    def move(self, x, y): self.pointer(x, y, 0)

    def click(self, x, y, btn=1, n=1, mods=()):
        for m in mods: self.keyev(m, 1)
        self.pointer(x, y, 0); time.sleep(0.4)
        hold, gap = (CLICK_HOLD, 0.12) if n == 1 else (DCLICK_HOLD, 0.05)    # a double click: both presses within the system's interval (0.5 s, the window server counts them)
        for _ in range(n):       # the press must last more than ~100 ms: a faster click is lost (one frame at 9 FPS)
            self.pointer(x, y, btn); _press_log(); time.sleep(hold); self.pointer(x, y, 0); time.sleep(gap)
        for m in reversed(mods): self.keyev(m, 0)
        self.settle()

    def drag(self, x1, y1, x2, y2, btn=1, mods=()):
        for m in mods: self.keyev(m, 1)
        self.pointer(x1, y1, 0); time.sleep(0.2); self.pointer(x1, y1, btn); time.sleep(0.25)
        steps = 14
        for i in range(1, steps + 1):
            self.pointer(x1 + (x2 - x1) * i / steps, y1 + (y2 - y1) * i / steps, btn); time.sleep(0.06)
        time.sleep(0.4); self.pointer(x2, y2, 0)
        for m in reversed(mods): self.keyev(m, 0)
        self.settle()

    # hold 5 s: the tile preview of the window manager is ordered in about 0.5 s after the pointer reaches the edge, but on the loaded VM the compositor shows it seconds later (e2e s36: c-2 of 20261216, the picture
    # at 2 s had the dragged window and no preview although the log says "preview: ordered")
    def dragshot(self, x1, y1, x2, y2, out, hold=5.0, mods=()):
        """press at 1, move to 2, keep the button down (the pointer wiggles by 1 px so that the guest keeps handling input), save a screenshot taken while the button is still down, release"""
        for m in mods: self.keyev(m, 1)
        self.pointer(x1, y1, 0); time.sleep(0.2); self.pointer(x1, y1, 1); time.sleep(0.25)
        steps = 14
        for i in range(1, steps + 1):
            self.pointer(x1 + (x2 - x1) * i / steps, y1 + (y2 - y1) * i / steps, 1); time.sleep(0.06)
        end = time.time() + hold; i = 0
        while time.time() < end: i += 1; self.pointer(x2 + (i & 1), y2, 1); time.sleep(0.06)
        self.pointer(x2, y2, 1); self.frame().save(out); time.sleep(0.2); self.pointer(x2, y2, 0)
        for m in reversed(mods): self.keyev(m, 0)
        self.settle()

    def scroll(self, x, y, n):
        b = 8 if n > 0 else 16
        self.pointer(x, y, 0)
        for _ in range(abs(int(n))):
            self.pointer(x, y, b); self.pointer(x, y, 0)
        self.settle()

    def mod(self, name):
        return {"cmd": self.cmd, "command": self.cmd, "shift": 0xffe1, "ctrl": 0xffe3, "control": 0xffe3,
                "alt": 0xffe9, "opt": 0xffe9, "option": 0xffe9}[name.lower()]

    def key(self, combo):
        parts = combo.split("+") if combo not in ("+", "plus") else ["plus"]
        if len(parts) > 1 and parts[-1] == "": parts = parts[:-2] + ["plus"]
        mods = [self.mod(p) for p in parts[:-1]]; k = keysym(parts[-1])
        for m in mods: self.keyev(m, 1)
        self.keyev(k, 1); time.sleep(KEY_HOLD); self.keyev(k, 0)
        for m in reversed(mods): self.keyev(m, 0)
        time.sleep(0.15); self.settle()

    def type(self, text):
        for c in text:
            if c == "\n": self.key("Return"); continue
            sh = c in SHIFTED
            if sh: self.keyev(0xffe1, 1)
            self.keyev(0x20 if c == " " else ord(c), 1); time.sleep(KEY_HOLD); self.keyev(0x20 if c == " " else ord(c), 0)
            if sh: self.keyev(0xffe1, 0)
            time.sleep(KEY_HOLD)
        self.settle()

    def frame(self):
        from PIL import Image
        w, h, s = self.w, self.h, self.s
        s.sendall(struct.pack(">BBHHHH", 3, 0, 0, 0, w, h))
        im = Image.new("RGB", (w, h)); got = 0
        while got < w * h:
            t = self.rd(1)[0]
            if t != 0:
                if t == 2: continue
                raise SystemExit("message %d" % t)
            self.rd(1)
            for _ in range(struct.unpack(">H", self.rd(2))[0]):
                x, y, rw, rh, enc = struct.unpack(">HHHHi", self.rd(12))
                if enc != 0: raise SystemExit("encoding %d" % enc)
                im.paste(Image.frombytes("RGB", (rw, rh), self.rd(rw * rh * 4), "raw", "BGRX"), (x, y)); got += rw * rh
        return im


def main(a):
    port = int(os.environ.get("VNC_PORT", "5909"))
    if a[:1] == ["-p"]: port = int(a[1]); a = a[2:]
    v = VNC(port); i = 0
    def n(k): return [float(x) for x in a[i + 1:i + 1 + k]]
    while i < len(a):
        c = a[i]
        if c == "move": v.move(*n(2)); i += 3
        elif c == "click": v.click(*n(2)); i += 3
        elif c == "dclick": v.click(*n(2), n=2); i += 3
        elif c == "rclick": v.click(*n(2), btn=4); i += 3
        elif c in ("cmdclick", "shiftclick", "altclick", "ctrlclick"):
            v.click(*n(2), mods=[v.mod(c[:-5])]); i += 3
        elif c == "down": v.pointer(*n(2), mask=1); i += 3
        elif c == "up": v.pointer(*n(2), mask=0); i += 3
        elif c == "drag": v.drag(*n(4)); i += 5
        elif c == "rdrag": v.drag(*n(4), btn=4); i += 5
        elif c == "cdrag": v.drag(*n(4), mods=[v.cmd]); i += 5
        elif c == "adrag": v.drag(*n(4), mods=[0xffe9]); i += 5
        elif c == "dragshot": v.dragshot(*n(4), a[i + 5]); i += 6
        elif c == "adragshot": v.dragshot(*n(4), a[i + 5], mods=[0xffe9]); i += 6
        elif c == "scroll": x, y, k = n(3); v.scroll(x, y, k); i += 4
        elif c == "key": v.key(a[i + 1]); i += 2
        elif c == "type": v.type(a[i + 1]); i += 2
        elif c == "sleep": time.sleep(float(a[i + 1])); i += 2
        elif c == "settle": v.settle(float(a[i + 1])); i += 2
        elif c == "shot": v.settle(SHOTSETTLE); v.frame().save(a[i + 1]); i += 2
        elif c == "crop":
            x, y, w, h = [int(t) for t in a[i + 2:i + 6]]; v.settle(SHOTSETTLE); v.frame().crop((x, y, x + w, y + h)).save(a[i + 1]); i += 6
        else: raise SystemExit("unknown command " + c)


if __name__ == "__main__":
    main(sys.argv[1:])
