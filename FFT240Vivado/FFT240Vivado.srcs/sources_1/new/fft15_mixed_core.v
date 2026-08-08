`timescale 1ns / 1ps

// 15 点 mixed-radix FFT core。
// 输入 x_re/x_im 按自然时间顺序打包：
//   x[0] 位于 [0*WIDTH +: WIDTH]，x[14] 位于 [14*WIDTH +: WIDTH]。
//
// 本模块采用 15 = 3 * 5 的 Cooley-Tukey 分解：
//   1. 先做 3 组 5 点 FFT：
//        part0 = FFT5(x[0], x[3], x[6],  x[9],  x[12])
//        part1 = FFT5(x[1], x[4], x[7],  x[10], x[13])
//        part2 = FFT5(x[2], x[5], x[8],  x[11], x[14])
//   2. 乘级间旋转因子：
//        t0[k] = part0[k]
//        t1[k] = part1[k] * W15^k
//        t2[k] = part2[k] * W15^(2*k)
//   3. 对每个 k=0..4 做一次 3 点 DFT 合并：
//        X[k + 0*5], X[k + 1*5], X[k + 2*5]
//
// 注意：当前 radix5 默认 SCALE_SHIFT=3，radix3 默认 SCALE_SHIFT=2，
// 因此本模块整体缩放为 1/32。和 numpy.fft.fft 对比时，需要补偿该缩放。
module fft15_mixed_core #(
    parameter WIDTH = 16,
    parameter FRAC  = 14
) (
    input clk,
    input rst_n,
    input start,
    input [15*WIDTH-1:0] x_re,
    input [15*WIDTH-1:0] x_im,
    output reg valid,
    output reg [15*WIDTH-1:0] y_re,
    output reg [15*WIDTH-1:0] y_im
);

    // W15^k = exp(-j*2*pi*k/15) 的 Q2.14 定点常量。
    localparam signed [WIDTH-1:0] W15_0_RE  =  16'sd16384;
    localparam signed [WIDTH-1:0] W15_0_IM  =  16'sd0;
    localparam signed [WIDTH-1:0] W15_1_RE  =  16'sd14968;
    localparam signed [WIDTH-1:0] W15_1_IM  = -16'sd6664;
    localparam signed [WIDTH-1:0] W15_2_RE  =  16'sd10963;
    localparam signed [WIDTH-1:0] W15_2_IM  = -16'sd12176;
    localparam signed [WIDTH-1:0] W15_3_RE  =  16'sd5063;
    localparam signed [WIDTH-1:0] W15_3_IM  = -16'sd15582;
    localparam signed [WIDTH-1:0] W15_4_RE  = -16'sd1713;
    localparam signed [WIDTH-1:0] W15_4_IM  = -16'sd16294;
    localparam signed [WIDTH-1:0] W15_5_RE  = -16'sd8192;
    localparam signed [WIDTH-1:0] W15_5_IM  = -16'sd14189;
    localparam signed [WIDTH-1:0] W15_6_RE  = -16'sd13255;
    localparam signed [WIDTH-1:0] W15_6_IM  = -16'sd9630;
    localparam signed [WIDTH-1:0] W15_7_RE  = -16'sd16026;
    localparam signed [WIDTH-1:0] W15_7_IM  = -16'sd3406;
    localparam signed [WIDTH-1:0] W15_8_RE  = -16'sd16026;
    localparam signed [WIDTH-1:0] W15_8_IM  =  16'sd3406;

    function signed [WIDTH-1:0] twiddle_re;
        input [3:0] idx;
        begin
            case (idx)
                4'd0: twiddle_re = W15_0_RE;
                4'd1: twiddle_re = W15_1_RE;
                4'd2: twiddle_re = W15_2_RE;
                4'd3: twiddle_re = W15_3_RE;
                4'd4: twiddle_re = W15_4_RE;
                4'd5: twiddle_re = W15_5_RE;
                4'd6: twiddle_re = W15_6_RE;
                4'd7: twiddle_re = W15_7_RE;
                default: twiddle_re = W15_8_RE;
            endcase
        end
    endfunction

    function signed [WIDTH-1:0] twiddle_im;
        input [3:0] idx;
        begin
            case (idx)
                4'd0: twiddle_im = W15_0_IM;
                4'd1: twiddle_im = W15_1_IM;
                4'd2: twiddle_im = W15_2_IM;
                4'd3: twiddle_im = W15_3_IM;
                4'd4: twiddle_im = W15_4_IM;
                4'd5: twiddle_im = W15_5_IM;
                4'd6: twiddle_im = W15_6_IM;
                4'd7: twiddle_im = W15_7_IM;
                default: twiddle_im = W15_8_IM;
            endcase
        end
    endfunction

    // 从打包输入总线中切出单个复数样本。
    wire signed [WIDTH-1:0] in_re [0:14];
    wire signed [WIDTH-1:0] in_im [0:14];

    genvar n;
    generate
        for (n = 0; n < 15; n = n + 1) begin : gen_unpack_input  //gen_unpack_input 是这个 generate 块的名字，也叫生成块标签
            assign in_re[n] = x_re[n*WIDTH +: WIDTH];
            assign in_im[n] = x_im[n*WIDTH +: WIDTH];
        end
    endgenerate

    // radix5 输出：part_re[s*5+k] 表示第 s 组 5 点 FFT 的第 k 个频点。
    wire signed [WIDTH-1:0] part_re [0:14];
    wire signed [WIDTH-1:0] part_im [0:14];

    fft240_bfly_radix5 #(
        .WIDTH(WIDTH),
        .FRAC(FRAC),
        .SCALE_SHIFT(3)
    ) u_fft5_part0 (
        .x0_re(in_re[0]),  .x0_im(in_im[0]),
        .x1_re(in_re[3]),  .x1_im(in_im[3]),
        .x2_re(in_re[6]),  .x2_im(in_im[6]),
        .x3_re(in_re[9]),  .x3_im(in_im[9]),
        .x4_re(in_re[12]), .x4_im(in_im[12]),
        .y0_re(part_re[0]), .y0_im(part_im[0]),
        .y1_re(part_re[1]), .y1_im(part_im[1]),
        .y2_re(part_re[2]), .y2_im(part_im[2]),
        .y3_re(part_re[3]), .y3_im(part_im[3]),
        .y4_re(part_re[4]), .y4_im(part_im[4])
    );

    fft240_bfly_radix5 #(
        .WIDTH(WIDTH),
        .FRAC(FRAC),
        .SCALE_SHIFT(3)
    ) u_fft5_part1 (
        .x0_re(in_re[1]),  .x0_im(in_im[1]),
        .x1_re(in_re[4]),  .x1_im(in_im[4]),
        .x2_re(in_re[7]),  .x2_im(in_im[7]),
        .x3_re(in_re[10]), .x3_im(in_im[10]),
        .x4_re(in_re[13]), .x4_im(in_im[13]),
        .y0_re(part_re[5]), .y0_im(part_im[5]),
        .y1_re(part_re[6]), .y1_im(part_im[6]),
        .y2_re(part_re[7]), .y2_im(part_im[7]),
        .y3_re(part_re[8]), .y3_im(part_im[8]),
        .y4_re(part_re[9]), .y4_im(part_im[9])
    );

    fft240_bfly_radix5 #(
        .WIDTH(WIDTH),
        .FRAC(FRAC),
        .SCALE_SHIFT(3)
    ) u_fft5_part2 (
        .x0_re(in_re[2]),  .x0_im(in_im[2]),
        .x1_re(in_re[5]),  .x1_im(in_im[5]),
        .x2_re(in_re[8]),  .x2_im(in_im[8]),
        .x3_re(in_re[11]), .x3_im(in_im[11]),
        .x4_re(in_re[14]), .x4_im(in_im[14]),
        .y0_re(part_re[10]), .y0_im(part_im[10]),
        .y1_re(part_re[11]), .y1_im(part_im[11]),
        .y2_re(part_re[12]), .y2_im(part_im[12]),
        .y3_re(part_re[13]), .y3_im(part_im[13]),
        .y4_re(part_re[14]), .y4_im(part_im[14])
    );

    // 级间 twiddle 之后的数据：tw_re[k*3+s] 表示第 k 个 3 点合并输入的第 s 路。
    wire signed [WIDTH-1:0] tw_re [0:14];
    wire signed [WIDTH-1:0] tw_im [0:14];

    genvar k_tw;
    generate
        for (k_tw = 0; k_tw < 5; k_tw = k_tw + 1) begin : gen_twiddle
            // s=0 时 W15^(0*k)=1，直接旁路。
            assign tw_re[k_tw*3] = part_re[k_tw];
            assign tw_im[k_tw*3] = part_im[k_tw];

            // s=1 时乘 W15^k。
            fft240_complex_mult #(
                .WIDTH(WIDTH),
                .FRAC(FRAC)
            ) u_tw_s1 (
                .ar(part_re[5+k_tw]),
                .ai(part_im[5+k_tw]),
                .br(twiddle_re(k_tw)),
                .bi(twiddle_im(k_tw)),
                .yr(tw_re[k_tw*3+1]),
                .yi(tw_im[k_tw*3+1])
            );

            // s=2 时乘 W15^(2*k)。
            fft240_complex_mult #(
                .WIDTH(WIDTH),
                .FRAC(FRAC)
            ) u_tw_s2 (
                .ar(part_re[10+k_tw]),
                .ai(part_im[10+k_tw]),
                .br(twiddle_re(2*k_tw)),
                .bi(twiddle_im(2*k_tw)),
                .yr(tw_re[k_tw*3+2]),
                .yi(tw_im[k_tw*3+2])
            );
        end
    endgenerate

    // 3 点合并输出。out_re[k + q*5] 就是自然频率顺序的 X[k + q*5]。
    wire signed [WIDTH-1:0] out_re [0:14];
    wire signed [WIDTH-1:0] out_im [0:14];

    genvar k3;
    generate
        for (k3 = 0; k3 < 5; k3 = k3 + 1) begin : gen_radix3_combine
            fft240_bfly_radix3 #(
                .WIDTH(WIDTH),
                .FRAC(FRAC),
                .SCALE_SHIFT(2)
            ) u_bfly3 (
                .x0_re(tw_re[k3*3]),
                .x0_im(tw_im[k3*3]),
                .x1_re(tw_re[k3*3+1]),
                .x1_im(tw_im[k3*3+1]),
                .x2_re(tw_re[k3*3+2]),
                .x2_im(tw_im[k3*3+2]),
                .y0_re(out_re[k3]),
                .y0_im(out_im[k3]),
                .y1_re(out_re[k3+5]),
                .y1_im(out_im[k3+5]),
                .y2_re(out_re[k3+10]),
                .y2_im(out_im[k3+10])
            );
        end
    endgenerate

    integer p;

    // start 有效时锁存组合 FFT 结果；valid 在同一个时钟沿拉高一个周期。
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid <= 1'b0;
            y_re <= {15*WIDTH{1'b0}};
            y_im <= {15*WIDTH{1'b0}};
        end else begin
            valid <= start;
            if (start) begin
                for (p = 0; p < 15; p = p + 1) begin
                    y_re[p*WIDTH +: WIDTH] <= out_re[p];
                    y_im[p*WIDTH +: WIDTH] <= out_im[p];
                end
            end
        end
    end

endmodule
