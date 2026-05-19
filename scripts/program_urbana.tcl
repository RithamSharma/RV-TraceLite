if {$argc < 1} {
    error "usage: program_urbana.tcl BITSTREAM ?HW_DEVICE?"
}

set bitstream [file normalize [lindex $argv 0]]
set requested_device ""
if {$argc >= 2} {
    set requested_device [lindex $argv 1]
}
if {![file isfile $bitstream]} {
    error "bitstream does not exist: $bitstream"
}

open_hw_manager
connect_hw_server -allow_non_jtag

set targets [get_hw_targets -quiet]
if {[llength $targets] == 0} {
    close_hw_manager
    error "no hardware target found; connect and power the Urbana board"
}
if {[llength $targets] > 1} {
    close_hw_manager
    error "multiple hardware targets found; disconnect unrelated targets and retry"
}
current_hw_target [lindex $targets 0]
open_hw_target

if {$requested_device ne ""} {
    set devices [get_hw_devices -quiet $requested_device]
} else {
    set devices {}
    foreach device [get_hw_devices -quiet] {
        set part [get_property PART $device]
        if {[string match -nocase "xc7s50*" $part]} {
            lappend devices $device
        }
    }
}

if {[llength $devices] == 0} {
    error "no XC7S50 hardware device found; connect and power the Urbana board"
}
if {[llength $devices] > 1} {
    error "multiple XC7S50 devices found; rerun with HW_DEVICE=<hardware device name>"
}

set device [lindex $devices 0]
current_hw_device $device
refresh_hw_device -update_hw_probes false $device
set_property PROGRAM.FILE $bitstream $device
program_hw_devices $device
refresh_hw_device -update_hw_probes false $device

puts "RVTRACE_PROGRAM_COMPLETE device=$device bitstream=$bitstream"
close_hw_manager
