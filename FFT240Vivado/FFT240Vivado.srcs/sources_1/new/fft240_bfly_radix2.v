`timescale 1ns / 1ps

// 基 2 FFT 蝶形单元。
// 输入 a、b 和旋转因子 W，计算：
// y0 = a + W*b
// y1 = a - W*b
// SCALE_SHIFT 用于每级缩放，降低级联 FFT 中的溢出风险。
module fft240_bfly_radix2 #(
    parameter WIDTH = 16,
    parameter FRAC  = 14,
    parameter SCALE_SHIFT = 1
) (
    input  signed [WIDTH-1:0] a_re,
    input  signed [WIDTH-1:0] a_im,
    input  signed [WIDTH-1:0] b_re,
    input  signed [WIDTH-1:0] b_im,
    input  signed [WIDTH-1:0] w_re,
    input  signed [WIDTH-1:0] w_im,
    output signed [WIDTH-1:0] y0_re,
    output signed [WIDTH-1:0] y0_im,
    output signed [WIDTH-1:0] y1_re,
    output signed [WIDTH-1:0] y1_im
);

    wire signed [WIDTH-1:0] bw_re;
    wire signed [WIDTH-1:0] bw_im;

    // 先将第二路输入 b 乘以当前级的 twiddle factor。
    fft240_complex_mult #(
        .WIDTH(WIDTH),
        .FRAC(FRAC)
    ) u_twiddle_mult (
        .ar(b_re),
        .ai(b_im),
        .br(w_re),
        .bi(w_im),
        .yr(bw_re),
        .yi(bw_im)
    );

    // 加法前扩展 1 位符号位，避免 a +/- W*b 的中间结果立即溢出。
    wire signed [WIDTH:0] sum_re  = $signed({a_re[WIDTH-1], a_re}) + $signed({bw_re[WIDTH-1], bw_re});
    wire signed [WIDTH:0] sum_im  = $signed({a_im[WIDTH-1], a_im}) + $signed({bw_im[WIDTH-1], bw_im});
    wire signed [WIDTH:0] diff_re = $signed({a_re[WIDTH-1], a_re}) - $signed({bw_re[WIDTH-1], bw_re});
    wire signed [WIDTH:0] diff_im = $signed({a_im[WIDTH-1], a_im}) - $signed({bw_im[WIDTH-1], bw_im});

    // 每级蝶形后缩放，当前基 2 默认右移 1 位，相当于除以 2。
    assign y0_re = (sum_re  >>> SCALE_SHIFT);   //使用算数移位符号，左边补符号位
    assign y0_im = (sum_im  >>> SCALE_SHIFT);
    assign y1_re = (diff_re >>> SCALE_SHIFT);
    assign y1_im = (diff_im >>> SCALE_SHIFT);

endmodule
