# Equal-depth trace transport only (CPU/UART excluded); post-synthesis estimates.
set root [file normalize [file join [file dirname [info script]] ..]]
set out [file join $root build v2 synth]
file mkdir $out
foreach top {trace_v1_transport trace_v2} {
    create_project -in_memory -part xc7s50csga324-1
    if {$top eq "trace_v1_transport"} {
        read_verilog -sv [list [file join $root rtl trace rvtrace_pkg.sv] \
            [file join $root rtl trace retire_classifier.sv] \
            [file join $root rtl trace trace_packet_encoder.sv] \
            [file join $root rtl fifo trace_fifo.sv] \
            [file join $root rtl uart packet_serializer.sv] \
            [file join $root v2 rtl trace_v1_transport.sv]]
    } else {
        read_verilog -sv [list [file join $root v2 rtl trace_v2_encoder.sv] \
            [file join $root v2 rtl trace_v2_serializer.sv] \
            [file join $root v2 rtl trace_v2.sv]]
    }
    set xdc [file join $out clock.xdc]
    set f [open $xdc w]
    puts $f {create_clock -period 10.000 [get_ports clk]}
    close $f
    read_xdc $xdc
    synth_design -top $top -part xc7s50csga324-1 -generic DEPTH=64
    report_utilization -file [file join $out ${top}_utilization.rpt]
    report_timing_summary -file [file join $out ${top}_timing.rpt]
    close_project
}
