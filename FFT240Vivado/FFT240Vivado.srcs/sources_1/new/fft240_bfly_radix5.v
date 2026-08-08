`timescale 1ns / 1ps

// 基 5 FFT 蝶形单元。
// 本模块直接展开 5 点 DFT：
//   y[q] = sum_{s=0}^{4} x[s] * W5^(q*s), q=0..4
// 这里 W5 = exp(-j*2*pi/5)。
//
// 这版避免在组合函数里使用取模、函数返回值拼接和可变宽度中间值，
// 对 Vivado 仿真和后续综合都更直观。
module fft240_bfly_radix5 #(
    parameter WIDTH = 16,
    parameter FRAC  = 14,
    parameter SCALE_SHIFT = 3
) (
    input  signed [WIDTH-1:0] x0_re,
    input  signed [WIDTH-1:0] x0_im,
    input  signed [WIDTH-1:0] x1_re,
    input  signed [WIDTH-1:0] x1_im,
    input  signed [WIDTH-1:0] x2_re,
    input  signed [WIDTH-1:0] x2_im,
    input  signed [WIDTH-1:0] x3_re,
    input  signed [WIDTH-1:0] x3_im,
    input  signed [WIDTH-1:0] x4_re,
    input  signed [WIDTH-1:0] x4_im,
    output signed [WIDTH-1:0] y0_re,
    output signed [WIDTH-1:0] y0_im,
    output signed [WIDTH-1:0] y1_re,
    output signed [WIDTH-1:0] y1_im,
    output signed [WIDTH-1:0] y2_re,
    output signed [WIDTH-1:0] y2_im,
    output signed [WIDTH-1:0] y3_re,
    output signed [WIDTH-1:0] y3_im,
    output signed [WIDTH-1:0] y4_re,
    output signed [WIDTH-1:0] y4_im
);

    // W5^0 到 W5^4 的 Q2.14 定点常量。
    localparam signed [WIDTH-1:0] W5_0_RE =  16'sd16384;
    localparam signed [WIDTH-1:0] W5_0_IM =  16'sd0;
    localparam signed [WIDTH-1:0] W5_1_RE =  16'sd5063;
    localparam signed [WIDTH-1:0] W5_1_IM = -16'sd15582;
    localparam signed [WIDTH-1:0] W5_2_RE = -16'sd13255;
    localparam signed [WIDTH-1:0] W5_2_IM = -16'sd9630;
    localparam signed [WIDTH-1:0] W5_3_RE = -16'sd13255;
    localparam signed [WIDTH-1:0] W5_3_IM =  16'sd9630;
    localparam signed [WIDTH-1:0] W5_4_RE =  16'sd5063;
    localparam signed [WIDTH-1:0] W5_4_IM =  16'sd15582;

    // y1 = x0 + W5^1*x1 + W5^2*x2 + W5^3*x3 + W5^4*x4
    wire signed [WIDTH-1:0] y1_m1_re;
    wire signed [WIDTH-1:0] y1_m1_im;
    wire signed [WIDTH-1:0] y1_m2_re;
    wire signed [WIDTH-1:0] y1_m2_im;
    wire signed [WIDTH-1:0] y1_m3_re;
    wire signed [WIDTH-1:0] y1_m3_im;
    wire signed [WIDTH-1:0] y1_m4_re;
    wire signed [WIDTH-1:0] y1_m4_im;

    // y2 = x0 + W5^2*x1 + W5^4*x2 + W5^1*x3 + W5^3*x4
    wire signed [WIDTH-1:0] y2_m1_re;
    wire signed [WIDTH-1:0] y2_m1_im;
    wire signed [WIDTH-1:0] y2_m2_re;
    wire signed [WIDTH-1:0] y2_m2_im;
    wire signed [WIDTH-1:0] y2_m3_re;
    wire signed [WIDTH-1:0] y2_m3_im;
    wire signed [WIDTH-1:0] y2_m4_re;
    wire signed [WIDTH-1:0] y2_m4_im;

    // y3 = x0 + W5^3*x1 + W5^1*x2 + W5^4*x3 + W5^2*x4
    wire signed [WIDTH-1:0] y3_m1_re;
    wire signed [WIDTH-1:0] y3_m1_im;
    wire signed [WIDTH-1:0] y3_m2_re;
    wire signed [WIDTH-1:0] y3_m2_im;
    wire signed [WIDTH-1:0] y3_m3_re;
    wire signed [WIDTH-1:0] y3_m3_im;
    wire signed [WIDTH-1:0] y3_m4_re;
    wire signed [WIDTH-1:0] y3_m4_im;

    // y4 = x0 + W5^4*x1 + W5^3*x2 + W5^2*x3 + W5^1*x4
    wire signed [WIDTH-1:0] y4_m1_re;
    wire signed [WIDTH-1:0] y4_m1_im;
    wire signed [WIDTH-1:0] y4_m2_re;
    wire signed [WIDTH-1:0] y4_m2_im;
    wire signed [WIDTH-1:0] y4_m3_re;
    wire signed [WIDTH-1:0] y4_m3_im;
    wire signed [WIDTH-1:0] y4_m4_re;
    wire signed [WIDTH-1:0] y4_m4_im;

    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_y1_m1 (
        .ar(x1_re), .ai(x1_im), .br(W5_1_RE), .bi(W5_1_IM), .yr(y1_m1_re), .yi(y1_m1_im)
    );
    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_y1_m2 (
        .ar(x2_re), .ai(x2_im), .br(W5_2_RE), .bi(W5_2_IM), .yr(y1_m2_re), .yi(y1_m2_im)
    );
    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_y1_m3 (
        .ar(x3_re), .ai(x3_im), .br(W5_3_RE), .bi(W5_3_IM), .yr(y1_m3_re), .yi(y1_m3_im)
    );
    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_y1_m4 (
        .ar(x4_re), .ai(x4_im), .br(W5_4_RE), .bi(W5_4_IM), .yr(y1_m4_re), .yi(y1_m4_im)
    );

    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_y2_m1 (
        .ar(x1_re), .ai(x1_im), .br(W5_2_RE), .bi(W5_2_IM), .yr(y2_m1_re), .yi(y2_m1_im)
    );
    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_y2_m2 (
        .ar(x2_re), .ai(x2_im), .br(W5_4_RE), .bi(W5_4_IM), .yr(y2_m2_re), .yi(y2_m2_im)
    );
    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_y2_m3 (
        .ar(x3_re), .ai(x3_im), .br(W5_1_RE), .bi(W5_1_IM), .yr(y2_m3_re), .yi(y2_m3_im)
    );
    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_y2_m4 (
        .ar(x4_re), .ai(x4_im), .br(W5_3_RE), .bi(W5_3_IM), .yr(y2_m4_re), .yi(y2_m4_im)
    );

    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_y3_m1 (
        .ar(x1_re), .ai(x1_im), .br(W5_3_RE), .bi(W5_3_IM), .yr(y3_m1_re), .yi(y3_m1_im)
    );
    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_y3_m2 (
        .ar(x2_re), .ai(x2_im), .br(W5_1_RE), .bi(W5_1_IM), .yr(y3_m2_re), .yi(y3_m2_im)
    );
    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_y3_m3 (
        .ar(x3_re), .ai(x3_im), .br(W5_4_RE), .bi(W5_4_IM), .yr(y3_m3_re), .yi(y3_m3_im)
    );
    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_y3_m4 (
        .ar(x4_re), .ai(x4_im), .br(W5_2_RE), .bi(W5_2_IM), .yr(y3_m4_re), .yi(y3_m4_im)
    );

    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_y4_m1 (
        .ar(x1_re), .ai(x1_im), .br(W5_4_RE), .bi(W5_4_IM), .yr(y4_m1_re), .yi(y4_m1_im)
    );
    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_y4_m2 (
        .ar(x2_re), .ai(x2_im), .br(W5_3_RE), .bi(W5_3_IM), .yr(y4_m2_re), .yi(y4_m2_im)
    );
    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_y4_m3 (
        .ar(x3_re), .ai(x3_im), .br(W5_2_RE), .bi(W5_2_IM), .yr(y4_m3_re), .yi(y4_m3_im)
    );
    fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_y4_m4 (
        .ar(x4_re), .ai(x4_im), .br(W5_1_RE), .bi(W5_1_IM), .yr(y4_m4_re), .yi(y4_m4_im)
    );

    wire signed [WIDTH+2:0] y0_re_sum = $signed({{3{x0_re[WIDTH-1]}}, x0_re}) +
                                        $signed({{3{x1_re[WIDTH-1]}}, x1_re}) +
                                        $signed({{3{x2_re[WIDTH-1]}}, x2_re}) +
                                        $signed({{3{x3_re[WIDTH-1]}}, x3_re}) +
                                        $signed({{3{x4_re[WIDTH-1]}}, x4_re});
    wire signed [WIDTH+2:0] y0_im_sum = $signed({{3{x0_im[WIDTH-1]}}, x0_im}) +
                                        $signed({{3{x1_im[WIDTH-1]}}, x1_im}) +
                                        $signed({{3{x2_im[WIDTH-1]}}, x2_im}) +
                                        $signed({{3{x3_im[WIDTH-1]}}, x3_im}) +
                                        $signed({{3{x4_im[WIDTH-1]}}, x4_im});

    wire signed [WIDTH+2:0] y1_re_sum = $signed({{3{x0_re[WIDTH-1]}}, x0_re}) +
                                        $signed({{3{y1_m1_re[WIDTH-1]}}, y1_m1_re}) +
                                        $signed({{3{y1_m2_re[WIDTH-1]}}, y1_m2_re}) +
                                        $signed({{3{y1_m3_re[WIDTH-1]}}, y1_m3_re}) +
                                        $signed({{3{y1_m4_re[WIDTH-1]}}, y1_m4_re});
    wire signed [WIDTH+2:0] y1_im_sum = $signed({{3{x0_im[WIDTH-1]}}, x0_im}) +
                                        $signed({{3{y1_m1_im[WIDTH-1]}}, y1_m1_im}) +
                                        $signed({{3{y1_m2_im[WIDTH-1]}}, y1_m2_im}) +
                                        $signed({{3{y1_m3_im[WIDTH-1]}}, y1_m3_im}) +
                                        $signed({{3{y1_m4_im[WIDTH-1]}}, y1_m4_im});

    wire signed [WIDTH+2:0] y2_re_sum = $signed({{3{x0_re[WIDTH-1]}}, x0_re}) +
                                        $signed({{3{y2_m1_re[WIDTH-1]}}, y2_m1_re}) +
                                        $signed({{3{y2_m2_re[WIDTH-1]}}, y2_m2_re}) +
                                        $signed({{3{y2_m3_re[WIDTH-1]}}, y2_m3_re}) +
                                        $signed({{3{y2_m4_re[WIDTH-1]}}, y2_m4_re});
    wire signed [WIDTH+2:0] y2_im_sum = $signed({{3{x0_im[WIDTH-1]}}, x0_im}) +
                                        $signed({{3{y2_m1_im[WIDTH-1]}}, y2_m1_im}) +
                                        $signed({{3{y2_m2_im[WIDTH-1]}}, y2_m2_im}) +
                                        $signed({{3{y2_m3_im[WIDTH-1]}}, y2_m3_im}) +
                                        $signed({{3{y2_m4_im[WIDTH-1]}}, y2_m4_im});

    wire signed [WIDTH+2:0] y3_re_sum = $signed({{3{x0_re[WIDTH-1]}}, x0_re}) +
                                        $signed({{3{y3_m1_re[WIDTH-1]}}, y3_m1_re}) +
                                        $signed({{3{y3_m2_re[WIDTH-1]}}, y3_m2_re}) +
                                        $signed({{3{y3_m3_re[WIDTH-1]}}, y3_m3_re}) +
                                        $signed({{3{y3_m4_re[WIDTH-1]}}, y3_m4_re});
    wire signed [WIDTH+2:0] y3_im_sum = $signed({{3{x0_im[WIDTH-1]}}, x0_im}) +
                                        $signed({{3{y3_m1_im[WIDTH-1]}}, y3_m1_im}) +
                                        $signed({{3{y3_m2_im[WIDTH-1]}}, y3_m2_im}) +
                                        $signed({{3{y3_m3_im[WIDTH-1]}}, y3_m3_im}) +
                                        $signed({{3{y3_m4_im[WIDTH-1]}}, y3_m4_im});

    wire signed [WIDTH+2:0] y4_re_sum = $signed({{3{x0_re[WIDTH-1]}}, x0_re}) +
                                        $signed({{3{y4_m1_re[WIDTH-1]}}, y4_m1_re}) +
                                        $signed({{3{y4_m2_re[WIDTH-1]}}, y4_m2_re}) +
                                        $signed({{3{y4_m3_re[WIDTH-1]}}, y4_m3_re}) +
                                        $signed({{3{y4_m4_re[WIDTH-1]}}, y4_m4_re});
    wire signed [WIDTH+2:0] y4_im_sum = $signed({{3{x0_im[WIDTH-1]}}, x0_im}) +
                                        $signed({{3{y4_m1_im[WIDTH-1]}}, y4_m1_im}) +
                                        $signed({{3{y4_m2_im[WIDTH-1]}}, y4_m2_im}) +
                                        $signed({{3{y4_m3_im[WIDTH-1]}}, y4_m3_im}) +
                                        $signed({{3{y4_m4_im[WIDTH-1]}}, y4_m4_im});

    assign y0_re = (y0_re_sum >>> SCALE_SHIFT);
    assign y0_im = (y0_im_sum >>> SCALE_SHIFT);
    assign y1_re = (y1_re_sum >>> SCALE_SHIFT);
    assign y1_im = (y1_im_sum >>> SCALE_SHIFT);
    assign y2_re = (y2_re_sum >>> SCALE_SHIFT);
    assign y2_im = (y2_im_sum >>> SCALE_SHIFT);
    assign y3_re = (y3_re_sum >>> SCALE_SHIFT);
    assign y3_im = (y3_im_sum >>> SCALE_SHIFT);
    assign y4_re = (y4_re_sum >>> SCALE_SHIFT);
    assign y4_im = (y4_im_sum >>> SCALE_SHIFT);

endmodule
