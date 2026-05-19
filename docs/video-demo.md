# Video demonstration mode

The current Urbana bitstream turns genuine retired control-flow events into a slow four-LED replay while preserving the complete UART trace. It is intended to make the otherwise microsecond-scale execution visible on camera.

## LED language

| Event | LED3..LED0 | Appearance |
|---|---|---|
| Branch | `0001` | LED0 |
| Direct or indirect jump | `0010` | LED1 |
| Call | `0100` | LED2 |
| Return | `1000` | LED3 |
| Trap | `1111` | all LEDs |
| Trace/display overflow | `1010` | alternating LEDs |

Each event is displayed for 300 ms, followed by a 100 ms dark gap. The supplied demo visibly replays three branches, two calls, two returns, one jump, and one trap. When replay finishes, LED0 resumes heartbeat and LED3 remains on because the demo deliberately ends in an illegal-instruction trap.

## Record the demonstration

1. Frame the four LEDs and pushbutton clearly, with the terminal visible beside the board or captured as a split screen.
2. Start the live receiver before resetting the FPGA:

   ```sh
   cd /home/rithams/Tra
   python3 tools/serial_trace.py \
     /dev/serial/by-id/usb-Xilinx_JTAG+Serial_88742923025D-if01-port0 \
     --baud 115200
   ```

3. Begin recording, then briefly press `BTN0`.
4. Capture the LED sequence and corresponding terminal events in the same uninterrupted shot.
5. Stop the receiver with Ctrl+C after the final trap and show its packet/byte statistics.

If the board has lost power, program it first with:

```sh
make VIVADO=/home/rithams/Vivado/2026.1/Vivado/bin/vivado program
```

The LED queue is observational. It cannot stall the processor, change trace packets, or conceal display loss; a full display queue sets the explicit `1010` overflow indication.
