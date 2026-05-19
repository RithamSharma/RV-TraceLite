set root [file normalize [file join [file dirname [info script]] ..]]
set out_dir [file join $root build vivado_baseline]
file mkdir $out_dir

read_verilog -sv [list \
    [file join $root rtl core simple_memory.sv] \
    [file join $root rtl top reset_conditioner.sv] \
    [file join $root rtl top urbana_baseline_top.sv]]
read_verilog [file join $root third_party picorv32 picorv32.v]
read_xdc [file join $root constraints urbana_rvtrace.xdc]

synth_design -top urbana_baseline_top -part xc7s50csga324-1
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
write_bitstream -force [file join $out_dir picorv32_baseline_urbana.bit]
puts "RVTRACE_BASELINE_VIVADO_COMPLETE output=$out_dir"
