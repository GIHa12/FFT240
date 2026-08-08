`timescale 1ns / 1ps

// 基 3 FFT 蝶形单元。
// 对 3 路输入执行一个 3 点 DFT：
// y0 = x0 + x1 + x2
// y1 = x0 + W3*x1 + W3^2*x2
// y2 = x0 + W3^2*x1 + W3*x2
// 这里的 W3 = exp(-j*2*pi/3)。
module fft240_bfly_radix3 #(
    parameter WIDTH = 16,
    parameter FRAC  = 14,
    parameter SCALE_SHIFT = 2
) (
    input  signed [WIDTH-1:0] x0_re,
    input  signed [WIDTH-1:0] x0_im,
    input  signed [WIDTH-1:0] x1_re,
    input  signed [WIDTH-1:0] x1_im,
    input  signed [WIDTH-1:0] x2_re,
    input  signed [WIDTH-1:0] x2_im,
    output signed [WIDTH-1:0] y0_re,
    output signed [WIDTH-1:0] y0_im,
    output signed [WIDTH-1:0] y1_re,
    output signed [WIDTH-1:0] y1_im,
    output signed [WIDTH-1:0] y2_re,
    output signed [WIDTH-1:0] y2_im
);

    // W3 和 W3^2 的 Q2.14 定点常量。
    localparam signed [WIDTH-1:0] W3_1_RE = -16'sd8192;   // -0.5
    localparam signed [WIDTH-1:0] W3_1_IM = -16'sd14189;  // -sqrt(3)/2
    localparam signed [WIDTH-1:0] W3_2_RE = -16'sd8192;
    localparam signed [WIDTH-1:0] W3_2_IM =  16'sd14189;

    wire signed [WIDTH-1:0] w1x1_re;
    wire signed [WIDTH-1:0] w1x1_im;
    wire signed [WIDTH-1:0] w2x1_re;
    wire signed [WIDTH-1:0] w2x1_im;
    wire signed [WIDTH-1:0] w1x2_re;
    wire signed [WIDTH-1:0] w1x2_im;
    wire signed [WIDTH-1:0] w2x2_re;
    wire signed [WIDTH-1:0] w2x2_im;

    // 分别计算 W3*x1、W3^2*x1、W3*x2、W3^2*x2。
    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_w1x1 (
        .ar(x1_re), .ai(x1_im), .br(W3_1_RE), .bi(W3_1_IM), .yr(w1x1_re), .yi(w1x1_im)
    );

    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_w2x1 (
        .ar(x1_re), .ai(x1_im), .br(W3_2_RE), .bi(W3_2_IM), .yr(w2x1_re), .yi(w2x1_im)
    );

    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_w1x2 (
        .ar(x2_re), .ai(x2_im), .br(W3_1_RE), .bi(W3_1_IM), .yr(w1x2_re), .yi(w1x2_im)
    );

    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_w2x2 (
        .ar(x2_re), .ai(x2_im), .br(W3_2_RE), .bi(W3_2_IM), .yr(w2x2_re), .yi(w2x2_im)
    );

    // 每个输出最多由 3 个复数相加，扩展 2 位用于保存中间结果。
    wire signed [WIDTH+1:0] y0_re_full = $signed({{2{x0_re[WIDTH-1]}}, x0_re}) +
                                         $signed({{2{x1_re[WIDTH-1]}}, x1_re}) +
                                         $signed({{2{x2_re[WIDTH-1]}}, x2_re});
    wire signed [WIDTH+1:0] y0_im_full = $signed({{2{x0_im[WIDTH-1]}}, x0_im}) +
                                         $signed({{2{x1_im[WIDTH-1]}}, x1_im}) +
                                         $signed({{2{x2_im[WIDTH-1]}}, x2_im});
    wire signed [WIDTH+1:0] y1_re_full = $signed({{2{x0_re[WIDTH-1]}}, x0_re}) +
                                         $signed({{2{w1x1_re[WIDTH-1]}}, w1x1_re}) +
                                         $signed({{2{w2x2_re[WIDTH-1]}}, w2x2_re});
    wire signed [WIDTH+1:0] y1_im_full = $signed({{2{x0_im[WIDTH-1]}}, x0_im}) +
                                         $signed({{2{w1x1_im[WIDTH-1]}}, w1x1_im}) +
                                         $signed({{2{w2x2_im[WIDTH-1]}}, w2x2_im});
    wire signed [WIDTH+1:0] y2_re_full = $signed({{2{x0_re[WIDTH-1]}}, x0_re}) +
                                         $signed({{2{w2x1_re[WIDTH-1]}}, w2x1_re}) +
                                         $signed({{2{w1x2_re[WIDTH-1]}}, w1x2_re});
    wire signed [WIDTH+1:0] y2_im_full = $signed({{2{x0_im[WIDTH-1]}}, x0_im}) +
                                         $signed({{2{w2x1_im[WIDTH-1]}}, w2x1_im}) +
                                         $signed({{2{w1x2_im[WIDTH-1]}}, w1x2_im});

    // 默认右移 2 位，留出基 3 蝶形的幅度增长裕量。
    assign y0_re = y0_re_full >>> SCALE_SHIFT;
    assign y0_im = y0_im_full >>> SCALE_SHIFT;
    assign y1_re = y1_re_full >>> SCALE_SHIFT;
    assign y1_im = y1_im_full >>> SCALE_SHIFT;
    assign y2_re = y2_re_full >>> SCALE_SHIFT;
    assign y2_im = y2_im_full >>> SCALE_SHIFT;

endmodule
