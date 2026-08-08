`timescale 1ns / 1ps

// 240 点复数双口 RAM。
// 实部和虚部分开存储：mem_re 存 real，mem_im 存 imag。
// 每个存储单元 WIDTH bit，默认 DEPTH=240，对应 240 个复数采样点。
module fft240_dual_port_ram #(
    parameter WIDTH = 16,
    parameter DEPTH = 240,
    parameter ADDR_WIDTH = 8
) (
    input clk,

    // A 口：当前顶层主要用于输入采样写入，也支持同步读。
    input we_a,
    input [ADDR_WIDTH-1:0] addr_a,
    input signed [WIDTH-1:0] din_a_re,
    input signed [WIDTH-1:0] din_a_im,
    output reg signed [WIDTH-1:0] dout_a_re,
    output reg signed [WIDTH-1:0] dout_a_im,

    // B 口：当前顶层主要用于输出读出，后续 FFT 调度也可用于第二路读写。
    input we_b,
    input [ADDR_WIDTH-1:0] addr_b,
    input signed [WIDTH-1:0] din_b_re,
    input signed [WIDTH-1:0] din_b_im,
    output reg signed [WIDTH-1:0] dout_b_re,
    output reg signed [WIDTH-1:0] dout_b_im
);

    // signed 表示按二进制补码解释，FFT 数据和中间结果都可能为负。
    // 两个独立数组分别保存复数的实部和虚部。
    reg signed [WIDTH-1:0] mem_re [0:DEPTH-1];
    reg signed [WIDTH-1:0] mem_im [0:DEPTH-1];

    // A 口同步写、同步读。
    always @(posedge clk) begin
        if (we_a) begin
            mem_re[addr_a] <= din_a_re;
            mem_im[addr_a] <= din_a_im;
        end
        dout_a_re <= mem_re[addr_a];
        dout_a_im <= mem_im[addr_a];
    end

    // B 口同步写、同步读。
    always @(posedge clk) begin
        if (we_b) begin
            mem_re[addr_b] <= din_b_re;
            mem_im[addr_b] <= din_b_im;
        end
        dout_b_re <= mem_re[addr_b];
        dout_b_im <= mem_im[addr_b];
    end

endmodule
