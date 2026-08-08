read_verilog -sv [glob ./FFT240Vivado.srcs/sources_1/new/*.v]
synth_design -top fft240_top -part xc7a100tfgg484-2 -rtl
exit
