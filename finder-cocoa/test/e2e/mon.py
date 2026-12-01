import socket, sys, time
s = socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); s.settimeout(3)
def rd():
    try: return s.recv(65536)
    except Exception: return b""
rd()
for c in sys.argv[2:]:
    s.sendall((c + "\n").encode()); time.sleep(1.0); rd()
