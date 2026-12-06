"""Independent tiny RV32I interpreter for the original three assembly images.
This deliberately does not claim RTL results. The terminal illegal word is
modelled as a trapping retirement with next PC equal to its own PC.
"""
import csv
import subprocess
from pathlib import Path
from codec import encode_model, decode, load_image, require_lossless

ROOT=Path(__file__).resolve().parents[1]


def run(image):
    pc=0; r=[0]*32; trace=[]; result=None
    def signed(x, n):
        return x-(1<<n) if x & (1<<(n-1)) else x
    for _ in range(10000):
        w=image[pc]; op=w&127
        rd=(w>>7)&31; s1=(w>>15)&31; s2=(w>>20)&31
        nxt=pc+4; trap=False
        if op==0x13 and (w>>12)&7==0:
            r[rd]=(r[s1]+signed(w>>20,12))&0xffffffff
        elif op==0x63 and (w>>12)&7==4:
            if signed(r[s1],32)<signed(r[s2],32):
                imm=((w&0x80000000)>>19)|((w&0x80)<<4)|((w&0x7e000000)>>20)|((w&0xf00)>>7)
                nxt=pc+signed(imm,13)
        elif op==0x6f:
            imm=((w&0x80000000)>>11)|(w&0xff000)|((w&0x100000)>>9)|((w&0x7fe00000)>>20)
            r[rd]=pc+4; nxt=pc+signed(imm,21)
        elif op==0x67:
            nxt=(r[s1]+signed(w>>20,12))&~1; r[rd]=pc+4
        elif op==0x23:
            imm=((w>>25)<<5)|((w>>7)&31)
            assert r[s1]+signed(imm,12)==0x300
            result=r[s2]
        elif w==0xffffffff:
            nxt=pc; trap=True
        else:
            raise ValueError(f'unsupported instruction {w:08x}')
        trace.append((pc,w,nxt,trap))
        pc=nxt; r[0]=0
        if trap:
            return trace,result
    raise RuntimeError('timeout')


def benchmark():
    subprocess.run(['python3','tools/build_workloads.py'],cwd=ROOT,check=True)
    baseline={r['workload']:r for r in csv.DictReader((ROOT/'results/evaluation.csv').open())}
    rows=[]
    for name,expected in [('sequential',64),('branch_heavy',20),('call_heavy',12)]:
        image=load_image(ROOT/'software/build'/f'{name}.hex')
        ret,result=run(image)
        assert result==expected and len(ret)==int(baseline[name]['retired_instructions'])
        raw=encode_model(ret); decoded=decode(raw,image); require_lossless(decoded,ret)
        n=len(ret)
        rows.append(dict(workload=name,retired=n,pc_only_bytes=4*n,full_retirement_bytes=12*n,
                         v1_wire_bytes=int(baseline[name]['trace_bytes']),v2_model_wire_bytes=len(raw),
                         v2_model_bytes_per_retired=round(len(raw)/n,5),
                         pc_compression=round(4*n/len(raw),5),full_compression=round(12*n/len(raw),5),
                         decoded_retirements=len(decoded.records),program_result=result))
    path=ROOT/'v2/results/model_evaluation.csv'
    with path.open('w',newline='') as f:
        w=csv.DictWriter(f,fieldnames=rows[0].keys(),lineterminator="\n"); w.writeheader(); w.writerows(rows)
    print(path.read_text())

if __name__=='__main__': benchmark()
