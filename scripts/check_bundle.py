from pathlib import Path
import re
root=Path(__file__).resolve().parents[1]
files=[]
for name in ('design_sources','simulation_sources'):
    for line in (root/'scripts'/f'{name}.txt').read_text().splitlines():
        p=root/line; assert p.is_file(),p; files.append(p)
modules={}
for p in files:
    t=re.sub(r'//[^\n]*|/\*.*?\*/','',p.read_text(),flags=re.S)
    for m in re.findall(r'\bmodule\s+(\w+)',t):
        assert m not in modules,m;modules[m]=p.name
    assert len(re.findall(r'\bmodule\b',t))==len(re.findall(r'\bendmodule\b',t)),p
    assert len(re.findall(r'\bbegin\b',t))==len(re.findall(r'\bend\b',t)),p
ucf=(root/'constraints/hydracore_top.ucf').read_text()
pins=re.findall(r'LOC\s*=\s*"([^\"]+)"',ucf);assert len(pins)==33 and len(set(pins))==33,(len(pins),pins)
print(f'STATIC BUNDLE CHECK: PASS ({len(files)} source files, {len(modules)} modules, {len(pins)} unique LOCs)')
print('Static check only; not compilation, simulation or synthesis.')
