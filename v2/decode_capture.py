"""Decode a binary v2 byte capture against a word-addressed instruction image."""
import argparse
import csv
import sys
from pathlib import Path
from codec import decode, load_image

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('capture',type=Path)
    p.add_argument('image',type=Path)
    p.add_argument('--output',type=Path,default=Path('decoded_pcs.csv'))
    args=p.parse_args()
    result=decode(args.capture.read_bytes(),load_image(args.image))
    with args.output.open('w',newline='') as f:
        writer=csv.writer(f)
        writer.writerow(['ordinal','pc','next_pc'])
        writer.writerows((i,f'0x{pc:08x}',f'0x{npc:08x}') for i,pc,npc in result.records)
    print(f'{len(result.records)} records, {result.frames} frames, END={result.ended}')
    print(f'gaps={result.gaps}, errors={result.errors}')
    # Do not claim losslessness without an independent ground-truth comparison.
    return int(bool(result.errors or result.gaps or not result.ended))

if __name__=='__main__': sys.exit(main())
