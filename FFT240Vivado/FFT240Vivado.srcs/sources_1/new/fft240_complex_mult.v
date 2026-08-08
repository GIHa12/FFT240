`timescale 1ns / 1ps

// 定点复数乘法器。
// 输入为两个复数 a = ar + j*ai、b = br + j*bi。
// 输出为 y = a * b = (ar*br - ai*bi) + j(ar*bi + ai*br)。
// WIDTH 表示输入/输出位宽，FRAC 表示小数位数，例如 WIDTH=16、FRAC=14 对应 Q2.14。
module fft240_complex_mult #(
    parameter WIDTH = 16,
    parameter FRAC  = 14
) (
    input  signed [WIDTH-1:0] ar,
    input  signed [WIDTH-1:0] ai,
    input  signed [WIDTH-1:0] br,
    input  signed [WIDTH-1:0] bi,
    output signed [WIDTH-1:0] yr,
    output signed [WIDTH-1:0] yi
);

    // 乘法后位宽变成 2*WIDTH，先保留完整乘积，后面再按 FRAC 右移恢复定点格式。
    wire signed [2*WIDTH-1:0] ar_br = ar * br;
    wire signed [2*WIDTH-1:0] ai_bi = ai * bi;
    wire signed [2*WIDTH-1:0] ar_bi = ar * bi;
    wire signed [2*WIDTH-1:0] ai_br = ai * br;

    // 复数乘法的实部和虚部公式。
    wire signed [2*WIDTH:0] real_full = ar_br - ai_bi;
    wire signed [2*WIDTH:0] imag_full = ar_bi + ai_br;

    // 算术右移 FRAC 位，相当于除以 2^FRAC，恢复到原始 Q 格式。
    wire signed [2*WIDTH:0] real_scaled = real_full >>> FRAC;
    wire signed [2*WIDTH:0] imag_scaled = imag_full >>> FRAC;

    // 当前版本直接截取低 WIDTH 位；后续若要提高鲁棒性，可以改成饱和截断。
    assign yr = real_scaled[WIDTH-1:0];
    assign yi = imag_scaled[WIDTH-1:0];

endmodule
