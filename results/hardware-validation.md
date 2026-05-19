# Urbana hardware validation

Physical validation completed on 2026-08-11 using an Urbana Boolean Board with Spartan-7 `xc7s50`. The board enumerated as FTDI `0403:6010`, Xilinx JTAG+Serial serial number `88742923025D`. Vivado 2026.1 programmed hardware device `xc7s50_0` with DONE high.

The official Urbana master XDC names B16 as `UART_TXD` and A16 as `UART_RXD`. Inspection of the [official Urbana schematic](https://www.realdigital.org/downloads/064514e67fbab05a00650ce69af02486.pdf) established that the names are from the FTDI bridge's perspective: FPGA-to-host data must drive A16, the bridge receive net. An initial B16 build produced zero captured bytes; after correcting the reduced constraint to A16, the physical UART emitted exactly 160 bytes at 115200 baud.

Capture facts:

- Bitstream SHA-256: `c3fdbff0f23a014b6c197359bf2105698ba51c54bcd227b6a653c99511e7767d`
- UART interface: Xilinx JTAG+Serial interface 1, `/dev/ttyUSB1` during this run
- Format: 115200 baud, 8 data bits, no parity, one stop bit
- Captured packets: 10
- Captured bytes: 160
- Capture SHA-256: `005a15c98e09f5de9c128f77a913b7c5d7b30874f980c7e18b1aa9c722116f71`
- Comparison with `build/sim_trace.hex`: byte-for-byte identical

The receiver was opened before programming so the short startup trace could not be missed. In one terminal:

```sh
stty -F /dev/ttyUSB1 115200 cs8 -cstopb -parenb raw -echo
timeout -s INT 25s dd if=/dev/ttyUSB1 of=/tmp/rvtrace-hardware.bin bs=1 status=none
```

While that command was waiting, the board was programmed from a second terminal with `make VIVADO=/home/rithams/Vivado/2026.1/Vivado/bin/vivado program`. The stable interface-1 `/dev/serial/by-id/` path should replace `/dev/ttyUSB1` on subsequent hosts.

The tracked packet-aligned capture is `results/hardware_trace.hex`. Decode it with:

```sh
python3 tools/decode_trace.py results/hardware_trace.hex
```

Decoded physical output:

```text
SYNC    PC=0x00000000
BRANCH  PC=0x00000010 TARGET=0x0000000c TAKEN
BRANCH  PC=0x00000010 TARGET=0x0000000c TAKEN
BRANCH  PC=0x00000010 TARGET=0x00000014 NOT-TAKEN
CALL    PC=0x00000014 TARGET=0x00000020
CALL    PC=0x0000002c TARGET=0x00000040
RETURN  PC=0x00000044 TARGET=0x00000030
RETURN  PC=0x0000003c TARGET=0x00000018
JUMP    PC=0x0000001c TARGET=0x00000048
TRAP    PC=0x0000004c TARGET=0x0000004c CAUSE=unavailable
packets=10 trace_bytes=160
```

This closes the physical-validation requirement: a bare-metal program executed on the FPGA, retirement-derived packets crossed the real FIFO/serializer/UART path, and the host reconstructed the expected control-flow sequence without packet loss or corruption.

## Video demonstration extension

After the byte-identical capture above, a separate observational LED replay queue was added and programmed on the same board. The current demonstration bitstream hash is `ba826547ebcc5b5fe6e33a4325a96e312197603001530445b0a3581e15466415`. The end-to-end regression confirms that this queue does not change any of the ten UART packets; it only slows copies of the nine control-flow event kinds for visible LED playback.
