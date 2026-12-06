"""Compile and simulate the actual PicoRV32/RVFI -> encoder -> FIFO -> byte link."""
import argparse
import csv
import os
from pathlib import Path
import subprocess
from codec import decode, load_image, require_lossless, encode_model
from build_workloads import build, expected_results, NAMES

ROOT=Path(__file__).resolve().parents[1]
SOURCES=['rtl/trace/rvtrace_pkg.sv','rtl/trace/retire_classifier.sv',
         'rtl/adapters/picorv32_rvfi_adapter.sv','rtl/core/simple_memory.sv',
         'rtl/core/rvtrace_core_system.sv','third_party/picorv32/picorv32.v',
         'v2/rtl/trace_v2_encoder.sv','v2/rtl/trace_v2_serializer.sv',
         'v2/rtl/trace_v2.sv','v2/tb/tb_core.sv']


def simulate(name, image, expected, depth, period, allow_loss=False):
    executable=ROOT/'build/v2'/f'{name}.vvp'
    # Verilator handles the existing v1 package and typed parameters.
    objdir=ROOT/'build/v2'/f'obj_{name}'
    subprocess.run(['verilator','--binary','--timing','-Wno-fatal','--top-module','tb_core',
                    '--Mdir',str(objdir),'-o',str(executable),'-DRISCV_FORMAL',
                    f'-DIMAGE="{image}"', f'-DDEPTH={depth}',f'-DBYTE_PERIOD={period}',
                    *SOURCES],cwd=ROOT,check=True,stdout=subprocess.DEVNULL)
    log=subprocess.check_output([str(executable)],cwd=ROOT,text=True)
    (ROOT/'build/v2'/f'{name}.log').write_text(log)
    ret=[]; raw=bytearray(); stats=None
    for line in log.splitlines():
        fields=line.split(',')
        if fields[0]=='RET':
            ret.append((*[int(v,16) for v in fields[1:4]],int(fields[4])))
        elif fields[0]=='BYTE':
            raw.append(int(fields[1],16))
        elif fields[0]=='STAT':
            stats=list(map(int,fields[1:]))
    assert stats is not None
    n,dropped,high,overflow,result,cycles=stats
    assert n==len(ret) and result==expected
    d=decode(raw,load_image(ROOT/image))
    if allow_loss and dropped:
        assert overflow and d.ended and not d.errors
        assert sum(b-a for a,b in d.gaps)==dropped
        assert all((p,n)==(ret[i][0],ret[i][2]) for i,p,n in d.records)
    else:
        assert not dropped and not overflow
        require_lossless(d,ret)
        assert raw==encode_model(ret), 'RTL/model wire mismatch'
    (ROOT/'build/v2'/f'{name}.bin').write_bytes(raw)
    return dict(workload=name,retired=n,pc_only_bytes=4*n,full_retirement_bytes=12*n,
                wire_bytes=len(raw),bytes_per_retired=round(len(raw)/n,5),
                pc_compression=round(4*n/len(raw),5),full_compression=round(12*n/len(raw),5),
                fifo_depth=depth,fifo_high_watermark=high,dropped_retirements=dropped,
                overflow=overflow,byte_period_cycles=period,cycles=cycles,
                decoded_retirements=len(d.records),lossless=not dropped,program_result=result)


def main():
    p=argparse.ArgumentParser()
    p.add_argument('--assembly-only',action='store_true')
    p.add_argument('--depth',type=int,default=64)
    p.add_argument('--period',type=int,default=1)
    args=p.parse_args()
    os.chdir(ROOT)
    (ROOT/'build/v2').mkdir(parents=True,exist_ok=True)
    subprocess.run(['python3','tools/build_workloads.py'],check=True)
    work=[('sequential','software/build/sequential.hex',64),
          ('branch_heavy','software/build/branch_heavy.hex',20),
          ('call_heavy','software/build/call_heavy.hex',12)]
    if not args.assembly_only:
        build()
        work.extend((name,f'build/v2/{name}.hex',v) for name,v in zip(NAMES,expected_results()))
    rows=[simulate(*w,args.depth,args.period) for w in work]
    rows.append(simulate('overflow_stress','software/build/call_heavy.hex',12,2,100,True))
    assert rows[-1]['dropped_retirements']>0
    path=ROOT/'build/v2/evaluation.csv'
    with path.open('w',newline='') as f:
        w=csv.DictWriter(f,fieldnames=rows[0].keys()); w.writeheader(); w.writerows(rows)
    print(path)

if __name__=='__main__': main()
