import random
import unittest
from codec import *
from model_benchmark import run
from build_workloads import expected_results
import subprocess
import tempfile
from pathlib import Path

NOP=0x13
JALR=0x8067
BRANCH=0xfe000ee3  # beq x0,x0,-4

class CodecTest(unittest.TestCase):
    def check(self, ret, image):
        raw=encode_model(ret)
        require_lossless(decode(raw,image),ret)
        return raw

    def test_original_workloads(self):
        subprocess.run(['python3','tools/build_workloads.py'],check=True)
        for name,expected,n in [('sequential',64,67),('branch_heavy',20,44),('call_heavy',12,40)]:
            image=load_image(f'software/build/{name}.hex')
            ret,result=run(image)
            self.assertEqual((len(ret),result),(n,expected))
            self.check(ret,image)

    def test_bitmap_mixed_outcomes_and_sync(self):
        rng=random.Random(19)
        image={0:NOP,4:BRANCH,8:0xff9ff06f} # jal x0,-8
        self.assertEqual(jump_delta(image[8]),-8)
        ret=[]; pc=0
        for _ in range(3000):
            w=image[pc]
            nxt=pc+4 if pc==0 else (0 if pc==8 or rng.randrange(2) else 8)
            ret.append((pc,w,nxt,False)); pc=nxt
        raw=self.check(ret,image)
        self.assertLess(len(raw),len(ret)*4)
        self.assertGreater(decode(raw,image).frames,40)

    def test_64_branch_bitmap(self):
        image={0:0x63}
        ret=[(0,0x63,0,False)]*64
        self.check(ret,image)

    def test_relative_target_widths_and_wrap(self):
        for delta in [-2147483648,-32769,-32768,-129,-128,-4,0,124,128,32764,32768,2147483644]:
            pc=0xfffffffc
            nxt=(pc+delta)&MASK
            self.check([(pc,JALR,nxt,False)],{pc:JALR})

    def test_trap_and_unexpected_pc(self):
        for trap in [True,False]:
            self.check([(0,NOP,0x100,trap),(0x100,NOP,0x104,False)],{0:NOP,0x100:NOP})

    def test_escaping_and_crc(self):
        pc=0x7e7d
        raw=self.check([(pc,NOP,pc+4,False)],{pc:NOP})
        self.assertIn(b'\x7d\x5e',raw)
        self.assertIn(b'\x7d\x5d',raw)
        changed=bytearray(raw); changed[3]^=1
        self.assertTrue(decode(changed,{pc:NOP}).errors)

    def test_recovery_and_trailing_loss(self):
        image={i*4:NOP for i in range(200)}
        ret=[(i*4,NOP,i*4+4,False) for i in range(200)]
        raw=self.check(ret,image)
        frames=[x for x in raw.split(b'\x7e') if x]
        for ix in range(4):
            damaged=frames.copy(); damaged.pop(ix)
            result=decode(b''.join(b'\x7e'+x+b'\x7e' for x in damaged),image)
            self.assertEqual(result.gaps,[(ix*64,min((ix+1)*64,200))])
            self.assertTrue(result.ended)
            self.assertFalse(result.errors)
            self.assertEqual(result.records,[(i,p,n) for i,(p,_,n,_) in enumerate(ret)
                                              if not ix*64<=i<(ix+1)*64])
        corrupt=bytearray(frames[1]); corrupt[3]^=1
        recovered=decode(b''.join(b'\x7e'+x+b'\x7e' for x in [frames[0],bytes(corrupt),*frames[2:]]),image)
        self.assertTrue(recovered.errors)
        self.assertEqual(recovered.gaps,[(64,128)])
        self.assertTrue(recovered.ended)
        self.assertFalse(decode(raw[:-15],image).ended)

    def test_native_workload_results(self):
        with tempfile.TemporaryDirectory() as td:
            src=Path(td)/'main.c'
            src.write_text('#include <stdio.h>\nunsigned workload(void);\nint main(void){printf("%u",workload());}\n')
            for i,expected in enumerate(expected_results()):
                exe=str(Path(td)/'test')
                subprocess.run(['cc','-O2',f'-DWORKLOAD={i}','v2/software/workloads.c',str(src),'-o',exe],check=True)
                self.assertEqual(int(subprocess.check_output([exe])),expected)

if __name__=='__main__': unittest.main()
