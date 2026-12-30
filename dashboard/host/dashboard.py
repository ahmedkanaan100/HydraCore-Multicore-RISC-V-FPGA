#!/usr/bin/env python3
"""Local-only HydraCore dashboard, Python 3 stdlib, Linux serial port."""
import argparse, csv, functools, http.server, json, os, select, struct, termios, threading, time
from pathlib import Path
FIELDS='cycles retired0 retired1 hits misses invalidations writebacks busy_cycles result0 result1 pc0 pc1'.split()
HTML='''<!doctype html><meta charset="utf-8"><title>HydraCore • Coherence X-Ray</title><style>
*{box-sizing:border-box}body{background:#0b1424;color:#dcecff;font:16px system-ui;max-width:1000px;margin:40px auto;padding:18px}h1{font-size:38px;margin:0}small{color:#7fa6c5}button{padding:12px 18px;background:#153c60;color:white;border:1px solid #5397c5;border-radius:6px;margin:12px 8px 12px 0;cursor:pointer}.cores,.metrics{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:12px}.box{background:#152539;border:1px solid #294760;padding:15px;border-radius:10px}.number{font: bold 25px monospace}.M{color:#f5a623}.S{color:#42e8b3}.I{color:#94a3b8}#status{margin:15px 0}#link{font-size:13px}</style>
<h1>HYDRACORE</h1><small>COHERENCE X-RAY • Ahmad Kanaan &amp; Khaled Kanaan • FPGA telemetry</small>
<div><button onclick="mode(0)">RUN FALSE SHARING</button><button onclick="mode(1)">FIX FALSE SHARING / RESTART</button></div><div id="status">Waiting for a valid FPGA frame…</div>
<div class="cores"><div class="box">CORE 0 / line 0<div id="c0" class="number">—</div></div><div class="box">CORE 1 / line 0<div id="c1" class="number">—</div></div></div><h3>Measured counters</h3><div class="metrics" id="metrics"></div><p id="link">No simulated data. The two cache tiles show address 0x000 only; rapid events between snapshots are not captured.</p>
<script>async function mode(m){try{let r=await fetch('/mode',{method:'POST',body:String(m)});if(!r.ok)throw Error(await r.text());}catch(e){alert(e)}}async function poll(){try{let d=await (await fetch('/state',{cache:'no-store'})).json();if(!d.cycles&&d.cycles!==0)return;let st=['I','S','M'];for(let i=0;i<2;i++){let el=document.getElementById('c'+i);el.textContent=st[d['line'+i]]||'?';el.className='number '+el.textContent}document.getElementById('status').textContent=(d.padded?'PADDED':'FALSE SHARING')+' | '+(d.fault?'FAULT':d.halted===3?'DONE':d.initialized?'RUNNING':'INITIALIZING')+' | '+(d.age>1?'STALE':'LIVE')+' | last event '+d.event;let fields=['cycles','retired0','retired1','hits','misses','invalidations','writebacks','busy_cycles','result0','result1','pc0','pc1','ipc','bus_util_pct'];document.getElementById('metrics').innerHTML=fields.map(k=>'<div class="box">'+k.replaceAll('_',' ')+'<div class="number">'+d[k]+'</div></div>').join('')}catch(e){}finally{setTimeout(poll,100)}}poll();</script>'''
def parse_frame(frame):
    if len(frame)!=56 or frame[:3]!=b'\xa5\x5a\x01' or frame[-1]!=13: return None
    checksum=0
    for b in frame[2:54]: checksum^=b
    if checksum!=frame[54]:return None
    flags,states,event=frame[3:6]
    d=dict(zip(FIELDS,struct.unpack('<12I',frame[6:54])))
    d.update(padded=flags&1,initialized=(flags>>1)&1,halted=(flags>>2)&3,fault=(flags>>4)&3,line0=states&3,line1=(states>>2)&3,event=event)
    d['ipc']=round((d['retired0']+d['retired1'])/max(1,d['cycles']),4)
    d['bus_util_pct']=round(100*d['busy_cycles']/max(1,d['cycles']),2)
    return d
def serial_open(path):
    fd=os.open(path,os.O_RDWR|os.O_NOCTTY|os.O_NONBLOCK)
    a=termios.tcgetattr(fd);a[0]=0;a[1]=0;a[2]=termios.CS8|termios.CREAD|termios.CLOCAL;a[3]=0;a[4]=a[5]=termios.B115200;a[6][termios.VMIN]=0;a[6][termios.VTIME]=0
    termios.tcsetattr(fd,termios.TCSANOW,a);termios.tcflush(fd,termios.TCIOFLUSH);return fd
class Link:
    def __init__(self,fd,csv_path):self.fd=fd;self.csv_path=csv_path;self.latest={};self.last=0;self.lock=threading.Lock()
    def receive(self):
        buf=bytearray();keys=['host_time']+FIELDS+['padded','initialized','halted','fault','line0','line1','event','ipc','bus_util_pct']
        with open(self.csv_path,'a',newline='') as f:
            w=csv.DictWriter(f,keys)
            if f.tell()==0:w.writeheader()
            while True:
                if not select.select([self.fd],[],[],0.2)[0]:continue
                try:chunk=os.read(self.fd,4096)
                except BlockingIOError:continue
                if not chunk:continue
                buf.extend(chunk)
                while True:
                    p=buf.find(b'\xa5\x5a')
                    if p<0:buf[:]=buf[-1:];break
                    del buf[:p]
                    if len(buf)<56:break
                    d=parse_frame(buf[:56])
                    if d is None:del buf[0];continue
                    del buf[:56]
                    with self.lock:self.latest=d;self.last=time.monotonic()
                    w.writerow(dict(d,host_time=time.time()));f.flush()
    def state(self):
        with self.lock:return dict(self.latest,age=round(time.monotonic()-self.last,2))
def main():
    p=argparse.ArgumentParser();p.add_argument('--port',default='/dev/ttyS0');p.add_argument('--http',type=int,default=8765);p.add_argument('--csv',default='hydra_telemetry.csv');a=p.parse_args()
    link=Link(serial_open(a.port),a.csv);threading.Thread(target=link.receive,daemon=True).start()
    class Handler(http.server.BaseHTTPRequestHandler):
        def reply(self,data,ctype='text/plain',status=200):
            self.send_response(status);self.send_header('Content-Type',ctype);self.send_header('Cache-Control','no-store');self.end_headers();self.wfile.write(data)
        def do_GET(self):
            if self.path=='/':self.reply(HTML.encode(),'text/html; charset=utf-8')
            elif self.path=='/state':self.reply(json.dumps(link.state()).encode(),'application/json')
            else:self.reply(b'Not found',status=404)
        def do_POST(self):
            if self.path!='/mode' or self.headers.get('Content-Length')!='1':return self.reply(b'Bad request',status=400)
            # No cross-origin requests; local browser only.
            if self.headers.get('Origin') not in (None,f'http://127.0.0.1:{a.http}',f'http://localhost:{a.http}'):return self.reply(b'Forbidden',status=403)
            data=self.rfile.read(1)
            if data not in (b'0',b'1'):return self.reply(b'Invalid mode',status=400)
            try:os.write(link.fd,data);self.reply(b'Command sent; verify FPGA status')
            except OSError as e:self.reply(str(e).encode(),status=503)
        def log_message(self,*args):pass
    print(f'Open http://127.0.0.1:{a.http} (serial {a.port}; CSV {a.csv})',flush=True)
    try:http.server.ThreadingHTTPServer(('127.0.0.1',a.http),Handler).serve_forever()
    except KeyboardInterrupt:pass
    finally:os.close(link.fd)
if __name__=='__main__':main()
