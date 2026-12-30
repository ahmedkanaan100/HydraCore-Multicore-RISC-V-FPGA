#!/usr/bin/env python3
"""Board-free viewer: select two actual recorded completed snapshots (not live)."""
import argparse
import http.server
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT/'scripts'))
from check_measurements import read_capture

PAGE = '''<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>HydraCore · Recorded benchmark</title>
<style>
*{box-sizing:border-box}body{background:#0b1424;color:#dcecff;font:16px system-ui;margin:0}main{max-width:1040px;margin:32px auto;padding:24px}h1{font-size:44px;margin:0}small,p{color:#a7bed2}button{font:inherit;padding:14px 20px;border-radius:8px;border:1px solid #416883;background:#162c44;color:white;cursor:pointer}button[aria-pressed=true]{background:#244a67;border-color:#8fc5f1}nav{display:flex;flex-wrap:wrap;gap:12px;margin:24px 0}.tiles{display:grid;grid-template-columns:repeat(auto-fit,minmax(190px,1fr));gap:12px}.tile{border:1px solid #2d465b;background:#142537;border-radius:10px;padding:16px}.value{font:bold 32px monospace;margin-top:6px}.tag{color:#f5b563;font:bold 13px system-ui;letter-spacing:.12em}.pad{color:#42e8b3}.warn{color:#f5a623}h2{font-size:21px}.track{height:9px;background:#22364a;border-radius:4px;margin-top:14px}.fill{height:100%;border-radius:4px;background:#f5a623}footer{margin-top:22px;font-size:14px;color:#a7bed2}a{color:#9dd9fa}
</style><main><div class="tag">RECORDED HARDWARE · v0.1.2 · NOT LIVE</div><h1>HYDRACORE</h1><p>Coherence X-Ray · Ahmad Kanaan &amp; Khaled Kanaan — equal co-developers</p>
<nav><button id="b0" aria-pressed="true">False sharing · same line</button><button id="b1" aria-pressed="false">Padded · separate lines</button></nav><h2 id="status"></h2><div class="tiles" id="metrics"></div><footer>These are actual completed UART snapshots from the included CSV. Selecting a mode only changes which recorded snapshot is shown; no FPGA command or simulation is performed. Cycle time excludes initialization and host overhead. Cache states refer only to address 0x000.</footer></main>
<script>
const rows=__ROWS__;
const names=[['cycles','Execution cycles'],['invalidations','Cache invalidations'],['writebacks','Dirty line writebacks'],['misses','Cache misses'],['hits','Cache hits'],['retired0','Core 0 retired'],['retired1','Core 1 retired'],['busy_cycles','Fabric busy cycles'],['result0','Core 0 result'],['result1','Core 1 result'],['ipc','Aggregate IPC'],['bus_util_pct','Fabric busy (%)']];
function choose(m){let r=rows[m];document.querySelector('#status').textContent=(m?'PADDED':'FALSE SHARING')+' · DONE · RECORDED';document.querySelector('#status').className=m?'pad':'warn';document.querySelector('#b0').setAttribute('aria-pressed',m===0?'true':'false');document.querySelector('#b1').setAttribute('aria-pressed',m===1?'true':'false');let metrics=document.querySelector('#metrics');metrics.replaceChildren();for(const [key,label] of names.concat([['line0','Core 0 / line 0'],['line1','Core 1 / line 0']])){let box=document.createElement('div');box.className='tile';let cap=document.createElement('div');cap.textContent=label;let v=document.createElement('div');v.className='value '+(m?'pad':'warn');v.textContent=key==='line0'||key==='line1'?['I','S','M'][Number(r[key])]:r[key];box.append(cap,v);metrics.append(box);}}
document.querySelector('#b0').onclick=()=>choose(0);document.querySelector('#b1').onclick=()=>choose(1);choose(0);
</script></html>'''


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--csv', type=Path, default=ROOT/'evidence/hardware/v0.1.2-telemetry.csv')
    p.add_argument('--http', type=int, default=8765)
    p.add_argument('--check', action='store_true')
    a = p.parse_args()
    counts, changes, duration, rows = read_capture(a.csv)
    print(f'RECORDED CAPTURE: PASS ({sum(counts.values())} snapshots, {changes} mode transitions)', flush=True)
    if a.check:
        return
    # Serialize only validated numeric fields; no external HTML or scripts.
    data = {mode: {k: float(v) if k in ('ipc','bus_util_pct') else int(v)
                   for k,v in row.items() if k not in ('elapsed_s','host_time')}
            for mode,row in rows.items()}
    page = PAGE.replace('__ROWS__', json.dumps(data, allow_nan=False)).encode()
    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            from urllib.parse import urlsplit
            if urlsplit(self.path).path != '/':
                self.send_error(404); return
            self.send_response(200)
            self.send_header('Content-Type','text/html; charset=utf-8')
            self.send_header('Content-Length',str(len(page)))
            self.send_header('Cache-Control','no-store')
            self.end_headers()
            self.wfile.write(page)
        def log_message(self,*args): pass
    with http.server.ThreadingHTTPServer(('127.0.0.1', a.http), Handler) as server:
        print(f'Open http://127.0.0.1:{server.server_port}/ (recorded data; no board)', flush=True)
        try: server.serve_forever()
        except KeyboardInterrupt: pass

if __name__=='__main__': main()
