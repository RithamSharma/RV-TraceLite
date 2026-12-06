"""Cross-compile deterministic C workloads; generate independent expected results."""
import os
import subprocess
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/v2'
NAMES = ['crc32', 'sorting', 'recursion', 'matmul']


def expected_results():
    def hash9(values):
        h=0
        for v in values:
            h=(9*h+v)&0xffffffff
        return h
    return [zlib.crc32(bytes.fromhex('78563412')), hash9(range(10)), 8,
            hash9([10*6+2*9,10*1+2*4,8*6+3*9,8*1+3*4])]


def build():
    OUT.mkdir(parents=True, exist_ok=True)
    prefix = os.environ.get('RISCV_PREFIX', 'riscv64-unknown-elf-')
    for i,name in enumerate(NAMES):
        elf=OUT/f'{name}.elf'
        subprocess.run([prefix+'gcc','-march=rv32i','-mabi=ilp32','-Os',
                        '-ffreestanding','-fno-builtin','-ffunction-sections','-fdata-sections',
                        '-fno-optimize-sibling-calls','-msmall-data-limit=0',
                        '-nostdlib','-nostartfiles','-Wl,--gc-sections',
                        '-T',str(ROOT/'v2/software/link.ld'),f'-DWORKLOAD={i}',
                        str(ROOT/'v2/software/start.S'),str(ROOT/'v2/software/workloads.c'),
                        '-o',str(elf)],check=True)
        binary=elf.with_suffix('.bin')
        subprocess.run([prefix+'objcopy','-O','binary',str(elf),str(binary)],check=True)
        data=binary.read_bytes()
        assert len(data)<=4096
        data=data.ljust(4096,b'\0')
        elf.with_suffix('.hex').write_text(''.join(f'{int.from_bytes(data[j:j+4],"little"):08x}\n'
                                                 for j in range(0,len(data),4)))
        with elf.with_suffix('.lst').open('w') as f:
            subprocess.run([prefix+'objdump','-d',str(elf)],stdout=f,check=True)


if __name__=='__main__':
    build()
