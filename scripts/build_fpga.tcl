# Vivado batch build script for LibreSDR B220 Mini (XC7A200T + AD9361)
#
# Usage (from repository root):
#   Linux / Vivado Tcl Shell:
#     vivado -mode batch -source scripts/build_fpga.tcl -tclargs 8
#   Windows PowerShell:
#     & "C:\Xilinx\Vivado\2025.1\bin\vivado.bat" -mode batch -source scripts\build_fpga.tcl -tclargs 8
#
# Outputs:
#   - usrp_b210_fpga.bin          (repository root, ready for UHD / release)
#   - build/usrp_b210_fpga.bin    (copy)
#   - build/timing_summary.rpt    (post-route STA report)
#   - build/utilization.rpt       (post-route resource report)
#   - build/clock_interaction.rpt (clock domain interaction report)
#   - build/cdc.rpt               (clock domain crossing structural report)
#   - build/drc.rpt               (post-route DRC report)

set script_dir [file dirname [file normalize [info script]]]
set repo_root  [file normalize [file join $script_dir ".."]]
set xpr_path   [file join $repo_root "src" "libresdr_b210.xpr"]
set out_dir    [file join $repo_root "build"]

set jobs 8
if { $argc >= 1 } {
    set arg0 [lindex $argv 0]
    if { [string is integer -strict $arg0] && $arg0 > 0 } {
        set jobs $arg0
    }
}

puts "============================================================"
puts " LibreSDR B220 Mini FPGA Build"
puts " Project : $xpr_path"
puts " Jobs    : $jobs"
puts "============================================================"

if { ![file exists $xpr_path] } {
    error "Vivado project not found: $xpr_path"
}

file mkdir $out_dir
open_project $xpr_path

# Refresh / upgrade active IP cores if opened in a newer Vivado release
set active_ips [get_ips -quiet {gen_clks fifo_short_2clk fifo_4k_2clk}]
if { [llength $active_ips] > 0 } {
    set locked_ips [get_ips -quiet -filter {IS_LOCKED == 1} $active_ips]
    if { [llength $locked_ips] > 0 } {
        puts "INFO: Upgrading locked IP cores: $locked_ips"
        upgrade_ip $locked_ips
    }
    foreach ip $active_ips {
        generate_target synthesis $ip
    }
}

# Ensure raw .bin bitstream generation is enabled for UHD FX3 loading
set_property STEPS.WRITE_BITSTREAM.ARGS.BIN_FILE true [get_runs impl_1]

# Run Synthesis
puts "INFO: Launching synth_1 with $jobs jobs..."
reset_run synth_1
launch_runs synth_1 -jobs $jobs
wait_on_run synth_1

set synth_status [get_property STATUS [get_runs synth_1]]
set synth_prog   [get_property PROGRESS [get_runs synth_1]]
puts "INFO: synth_1 finished: status='$synth_status', progress='$synth_prog'"
if { $synth_prog ne "100%" || [string match "*ERROR*" $synth_status] } {
    error "Synthesis failed ($synth_status). Check src/libresdr_b210.runs/synth_1/runme.log"
}

# Run Implementation through Bitstream
puts "INFO: Launching impl_1 (-to_step write_bitstream) with $jobs jobs..."
reset_run impl_1
launch_runs impl_1 -to_step write_bitstream -jobs $jobs
wait_on_run impl_1

set impl_status [get_property STATUS [get_runs impl_1]]
set impl_prog   [get_property PROGRESS [get_runs impl_1]]
puts "INFO: impl_1 finished: status='$impl_status', progress='$impl_prog'"
if { $impl_prog ne "100%" || [string match "*ERROR*" $impl_status] } {
    error "Implementation/Bitstream failed ($impl_status). Check src/libresdr_b210.runs/impl_1/runme.log"
}

# Export post-route reports
open_run impl_1
report_timing_summary -delay_type min_max -report_unconstrained -check_timing_verbose -max_paths 20 -input_pins -file [file join $out_dir "timing_summary.rpt"]
report_clock_interaction -delay_type min_max -significant_digits 3 -file [file join $out_dir "clock_interaction.rpt"]
report_cdc -details -file [file join $out_dir "cdc.rpt"]
report_utilization -file [file join $out_dir "utilization.rpt"]
report_drc -file [file join $out_dir "drc.rpt"]

set wns [get_property STATS.WNS [get_runs impl_1]]
set whs [get_property STATS.WHS [get_runs impl_1]]
set tns [get_property STATS.TNS [get_runs impl_1]]
set ths [get_property STATS.THS [get_runs impl_1]]

# Copy generated .bin bitstream to build/ and repository root
set impl_dir [get_property DIRECTORY [get_runs impl_1]]
set src_bin  [file join $impl_dir "libresdr_b210.bin"]
if { ![file exists $src_bin] } {
    error "Expected bitstream binary not found: $src_bin"
}

set dst_build [file join $out_dir "usrp_b210_fpga.bin"]
set dst_root  [file join $repo_root "usrp_b210_fpga.bin"]
file copy -force $src_bin $dst_build
file copy -force $src_bin $dst_root

puts "============================================================"
puts " Build Complete"
puts " WNS : $wns ns   TNS : $tns ns"
puts " WHS : $whs ns   THS : $ths ns"
puts " BIN : $dst_root"
puts " RPT : [file join $out_dir timing_summary.rpt]"
puts "============================================================"

if { ($wns ne "" && $wns < 0) || ($whs ne "" && $whs < 0) } {
    puts "WARNING: Negative timing slack detected (WNS=$wns, WHS=$whs). Inspect build/timing_summary.rpt before deploying!"
} else {
    puts "PASS: All timing constraints met (WNS=$wns ns, WHS=$whs ns)."
}

close_project
