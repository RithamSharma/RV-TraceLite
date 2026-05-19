set root [file normalize [file join [file dirname [info script]] ..]]
set out_dir [file join $root build vivado]
file mkdir $out_dir

set original_rtl [list \
    [file join $root rtl trace rvtrace_pkg.sv] \
    [file join $root rtl trace retire_classifier.sv] \
    [file join $root rtl trace trace_packet_encoder.sv] \
    [file join $root rtl fifo trace_fifo.sv] \
    [file join $root rtl uart packet_serializer.sv] \
    [file join $root rtl uart uart_tx.sv] \
    [file join $root rtl adapters picorv32_rvfi_adapter.sv] \
    [file join $root rtl core simple_memory.sv] \
    [file join $root rtl core rvtrace_core_system.sv] \
    [file join $root rtl top trace_event_visualizer.sv] \
    [file join $root rtl top rvtrace_uart_system.sv] \
    [file join $root rtl top reset_conditioner.sv] \
    [file join $root rtl top urbana_rvtrace_top.sv]]

set picorv32_source [file join $root third_party picorv32 picorv32.v]
set picorv32_wrapper [file join $out_dir picorv32_rvfi_compile.sv]
set wrapper_file [open $picorv32_wrapper w]
puts $wrapper_file {`define RISCV_FORMAL}
puts $wrapper_file [format {`include "%s"} $picorv32_source]
close $wrapper_file

# Vivado 2026.1 accepts preprocessor definitions only in compile-unit mode.
# A generated wrapper keeps the upstream source untouched while exposing RVFI.
read_verilog -sv [concat $original_rtl [list $picorv32_wrapper]]
read_xdc [file join $root constraints urbana_rvtrace.xdc]

synth_design -top urbana_rvtrace_top -part xc7s50csga324-1
write_checkpoint -force [file join $out_dir post_synth.dcp]
report_utilization -file [file join $out_dir post_synth_utilization.rpt]
report_timing_summary -file [file join $out_dir post_synth_timing.rpt]

opt_design
place_design
phys_opt_design
route_design
write_checkpoint -force [file join $out_dir post_route.dcp]
report_utilization -file [file join $out_dir post_route_utilization.rpt]
report_timing_summary -max_paths 20 -file [file join $out_dir post_route_timing.rpt]
report_drc -file [file join $out_dir post_route_drc.rpt]
report_methodology -file [file join $out_dir post_route_methodology.rpt]
write_bitstream -force [file join $out_dir rvtrace_lite_urbana.bit]

puts "RVTRACE_VIVADO_COMPLETE output=$out_dir"
