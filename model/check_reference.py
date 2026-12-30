"""Independent architectural reference for demo instruction stream and MSI ownership.
Not an RTL simulator or a substitute for the ISE tests."""
from pathlib import Path
import re, random, importlib.util, struct
root=Path(__file__).resolve().parents[1]
rom=(root/'rtl/memory/hydra_program.v').read_text()
words=[int(v,16) for v in re.findall(r"instr=32'h([0-9a-fA-F]{8})",rom)][:7]
assert len(words)==7,words
# independent RV32I interpreter for the actual firmware subset
for base in (0,4,16):
    image=[(base<<20)|0x93]+words
    regs=[0]*32;mem={};pc=0;retired=0
    def sign(v,b):return (v^(1<<(b-1)))-(1<<(b-1))
    while retired<1000:
        ins=image[pc//4];op=ins&127;rd=(ins>>7)&31;rs1=(ins>>15)&31;rs2=(ins>>20)&31;retired+=1;npc=pc+4
        if ins==0x00100073:break
        if op==0x13:regs[rd]=(regs[rs1]+sign(ins>>20,12))&0xffffffff
        elif op==3:regs[rd]=mem.get(regs[rs1]+sign(ins>>20,12),0)
        elif op==0x23:mem[regs[rs1]+sign(((ins>>25)<<5)|rd,12)]=regs[rs2]
        elif op==0x63:
            imm=((ins>>31)<<12)|(((ins>>7)&1)<<11)|(((ins>>25)&63)<<5)|(((ins>>8)&15)<<1)
            if regs[rs1]!=regs[rs2]:npc=pc+sign(imm,13)
        else:raise AssertionError(hex(ins))
        regs[0]=0;pc=npc
    assert retired==643 and regs[3]==128 and mem[base]==128
    print(f'FIRMWARE REFERENCE: PASS base={base} retired={retired} value={regs[3]}')
# Verify host parser and checksum rejection.
spec=importlib.util.spec_from_file_location('dash',root/'dashboard/host/dashboard.py');dash=importlib.util.module_from_spec(spec);spec.loader.exec_module(dash)
payload=bytes([1,15,2,4])+struct.pack('<12I',*range(12));check=0
for b in payload:check^=b
frame=b'\xa5\x5a'+payload+bytes([check,13]);parsed=dash.parse_frame(frame)
assert parsed['cycles']==0 and parsed['pc1']==11 and parsed['line0']==2 and parsed['halted']==3
bad=bytearray(frame);bad[8]^=1;assert dash.parse_frame(bad) is None
print('HOST FRAME PARSER: PASS (valid + corrupted frame)')
