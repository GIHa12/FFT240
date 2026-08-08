# Run this script from Vivado Tcl Console:
#   source D:/PythonProject/FFT/FFT240Vivado/sim/run_fft240_tb.tcl
#
# The script adds RTL and testbench files to the opened project, marks them as
# SystemVerilog, launches simulation, and runs until tb_fft240_top calls $finish.

set project_dir [file normalize [file join [file dirname [info script]] ".."]]
cd $project_dir

# 如果当前已经打开了错误的仿真顶层，例如 fft240_top，先关闭它。
catch {close_sim}

set src_dir [file normalize "$project_dir/FFT240Vivado.srcs/sources_1/new"]
set sim_dir [file normalize "$project_dir/FFT240Vivado.srcs/sim_1/new"]

set rtl_files [list \
    "$src_dir/fft240_complex_mult.v" \
    "$src_dir/fft240_bfly_radix2.v" \
    "$src_dir/fft240_bfly_radix3.v" \
    "$src_dir/fft240_bfly_radix5.v" \
    "$src_dir/fft16_radix2_core.v" \
    "$src_dir/fft15_mixed_core.v" \
    "$src_dir/fft240_twiddle_rom.v" \
    "$src_dir/fft240_ctrl.v" \
    "$src_dir/fft240_top.v" \
]

set tb_file "$sim_dir/tb_fft240_top.sv"

add_files -norecurse -fileset sources_1 $rtl_files
add_files -norecurse -fileset sim_1 $tb_file

foreach f [concat $rtl_files [list $tb_file]] {
    set_property file_type SystemVerilog [get_files $f]
}

set_property SOURCE_SET sources_1 [get_filesets sim_1]
set_property top tb_fft240_top [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

set_property top tb_fft240_top [get_filesets sim_1]
launch_simulation -simset sim_1
run all
