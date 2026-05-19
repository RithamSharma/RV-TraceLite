# RVTrace-Lite subset derived from the user-supplied Urbana constraints V2I1,
# dated 2023-01-03. Only top-level ports used by this design are constrained.

# 100 MHz on-board oscillator
set_property -dict {PACKAGE_PIN N15 IOSTANDARD LVCMOS33} [get_ports {CLK_100MHZ}]
create_clock -period 10.000 -name CLK_100MHZ [get_ports {CLK_100MHZ}]

# Pushbutton BTN[0], documented active-high; reset_conditioner synchronizes it.
set_property -dict {PACKAGE_PIN J2 IOSTANDARD LVCMOS25} [get_ports {BTN0}]

# The master-XDC names are from the FTDI bridge's perspective. UART_RXD on A16
# is the bridge receive input, so this is the FPGA-to-host transmit path.
set_property -dict {PACKAGE_PIN A16 IOSTANDARD LVCMOS33} [get_ports {UART_TXD}]

# Status LEDs: heartbeat, activity, overflow, trap.
set_property -dict {PACKAGE_PIN C13 IOSTANDARD LVCMOS33} [get_ports {LED[0]}]
set_property -dict {PACKAGE_PIN C14 IOSTANDARD LVCMOS33} [get_ports {LED[1]}]
set_property -dict {PACKAGE_PIN D14 IOSTANDARD LVCMOS33} [get_ports {LED[2]}]
set_property -dict {PACKAGE_PIN D15 IOSTANDARD LVCMOS33} [get_ports {LED[3]}]

# BTN0 is asynchronous and terminates in the explicitly tagged synchronizer.
# UART and LEDs have no external synchronous capture clock, so input/output
# delay constraints do not apply to these board-facing asynchronous signals.
set_false_path -from [get_ports {BTN0}]
set_false_path -to [get_ports {UART_TXD LED[*]}]

set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property BITSTREAM.Config.SPI_buswidth 4 [current_design]
