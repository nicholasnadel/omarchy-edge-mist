"""Exercise the visual feedback only. No input is sent to the compositor."""
import socket, time, os, json, subprocess
from pathlib import Path
def query(k):
    return json.loads(subprocess.check_output(['hyprctl','-j',k]))
pid=next(i['pid'] for i in query('instances') if i['instance']==os.environ['HYPRLAND_INSTANCE_SIGNATURE'])
def layers():
    return [[e[i] for i in ('x','y','w','h')] for m in query('layers').values() for ll in m['levels'].values() for e in ll if e['namespace']=='edge-mist']
def send(n,dx,dy):
    with socket.socket(socket.AF_UNIX,socket.SOCK_STREAM) as s:
        s.connect(f'{os.environ["XDG_RUNTIME_DIR"]}/edge-mist-{pid}.sock')
        s.sendall(f'{n} 1000 0 0\n'.encode())
        for i in range(1,21):
            s.sendall(f'{n} {1000+i*9} {dx*8200} {dy*8200}\n'.encode())
            time.sleep(.009)
        print(n, dx,dy,layers(),flush=True)
        s.sendall(b'0 1190 0 0\n')
    time.sleep(.55)
    print('idle',layers(),flush=True)
if __name__=='__main__':
    focus=query('activewindow').get('address')
    for n,x,y in ((3,-1,0),(4,1,0),(3,0,-1),(4,0,1),(4,0,-1)):
        send(n,x,y)
    print('unchanged focus:',focus==query('activewindow').get('address'))
