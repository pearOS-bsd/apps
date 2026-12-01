# drive the VM's serial console: ser.py SOCK "line" ... ; prints what comes back
import socket, sys, time
s = socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); s.settimeout(1)
def rd(wait):
    out = b""; end = time.time() + wait
    while time.time() < end:
        try:
            d = s.recv(65536)
            if not d: break
            out += d
        except socket.timeout: pass
    return out.decode("utf-8", "replace")
for line in sys.argv[2:]:
    s.sendall((line + "\r").encode()); print(rd(3.5), end="")
