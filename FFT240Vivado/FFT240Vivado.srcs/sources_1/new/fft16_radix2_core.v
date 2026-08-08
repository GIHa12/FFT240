`timescale 1ns / 1ps

// 16 点 radix-2 FFT core。
// 输入 x_re/x_im 按自然时间顺序打包：
//   x[0] 位于 [0*WIDTH +: WIDTH]，x[15] 位于 [15*WIDTH +: WIDTH]。
// 内部先做 4 bit 位反转重排，再执行 4 级 DIT radix-2 蝶形网络。
// 输出 y_re/y_im 为自然频率顺序：
//   X[0] 位于 [0*WIDTH +: WIDTH]，X[15] 位于 [15*WIDTH +: WIDTH]。
//
// 注意：每个 fft240_bfly_radix2 默认 SCALE_SHIFT=1，因此 4 级之后整体缩放为 1/16。
// 和 numpy.fft.fft 对比时，需要把本模块输出乘以 16，或者后续调整缩放策略。
module fft16_radix2_core #(
    parameter WIDTH = 16,
    parameter FRAC  = 14
) (
    input clk,
    input rst_n,
    input start,
    input [16*WIDTH-1:0] x_re,
    input [16*WIDTH-1:0] x_im,
    output reg valid,
    output reg [16*WIDTH-1:0] y_re,
    output reg [16*WIDTH-1:0] y_im
);

    // W16^k = exp(-j*2*pi*k/16) 的 Q2.14 定点常量。
    localparam signed [WIDTH-1:0] W16_0_RE =  16'sd16384;
    localparam signed [WIDTH-1:0] W16_0_IM =  16'sd0;
    localparam signed [WIDTH-1:0] W16_1_RE =  16'sd15137;
    localparam signed [WIDTH-1:0] W16_1_IM = -16'sd6270;
    localparam signed [WIDTH-1:0] W16_2_RE =  16'sd11585;
    localparam signed [WIDTH-1:0] W16_2_IM = -16'sd11585;
    localparam signed [WIDTH-1:0] W16_3_RE =  16'sd6270;
    localparam signed [WIDTH-1:0] W16_3_IM = -16'sd15137;
    localparam signed [WIDTH-1:0] W16_4_RE =  16'sd0;
    localparam signed [WIDTH-1:0] W16_4_IM = -16'sd16384;
    localparam signed [WIDTH-1:0] W16_5_RE = -16'sd6270;
    localparam signed [WIDTH-1:0] W16_5_IM = -16'sd15137;
    localparam signed [WIDTH-1:0] W16_6_RE = -16'sd11585;
    localparam signed [WIDTH-1:0] W16_6_IM = -16'sd11585;
    localparam signed [WIDTH-1:0] W16_7_RE = -16'sd15137;
    localparam signed [WIDTH-1:0] W16_7_IM = -16'sd6270;

    function signed [WIDTH-1:0] twiddle_re;
        input [2:0] idx;
        begin
            case (idx)
                3'd0: twiddle_re = W16_0_RE;
                3'd1: twiddle_re = W16_1_RE;
                3'd2: twiddle_re = W16_2_RE;
                3'd3: twiddle_re = W16_3_RE;
                3'd4: twiddle_re = W16_4_RE;
                3'd5: twiddle_re = W16_5_RE;
                3'd6: twiddle_re = W16_6_RE;
                default: twiddle_re = W16_7_RE;
            endcase
        end
    endfunction

    function signed [WIDTH-1:0] twiddle_im;
        input [2:0] idx;
        begin
            case (idx)
                3'd0: twiddle_im = W16_0_IM;
                3'd1: twiddle_im = W16_1_IM;
                3'd2: twiddle_im = W16_2_IM;
                3'd3: twiddle_im = W16_3_IM;
                3'd4: twiddle_im = W16_4_IM;
                3'd5: twiddle_im = W16_5_IM;
                3'd6: twiddle_im = W16_6_IM;
                default: twiddle_im = W16_7_IM;
            endcase
        end
    endfunction

    // 各级之间的连线。stage0_in 是位反转后的输入。
    wire signed [WIDTH-1:0] stage0_in_re [0:15];
    wire signed [WIDTH-1:0] stage0_in_im [0:15];
    wire signed [WIDTH-1:0] stage1_re    [0:15];
    wire signed [WIDTH-1:0] stage1_im    [0:15];
    wire signed [WIDTH-1:0] stage2_re    [0:15];
    wire signed [WIDTH-1:0] stage2_im    [0:15];
    wire signed [WIDTH-1:0] stage3_re    [0:15];
    wire signed [WIDTH-1:0] stage3_im    [0:15];
    wire signed [WIDTH-1:0] stage4_re    [0:15];
    wire signed [WIDTH-1:0] stage4_im    [0:15];

    // DIT FFT 需要位反转输入，经过 4 级蝶形后得到自然频率顺序输出。
    assign stage0_in_re[0]  = x_re[0*WIDTH  +: WIDTH]; //+: 表示从某个起始 bit 开始，向高位方向取固定宽度。vector[start +: width]等价于：vector[start + width - 1 : start]
    assign stage0_in_im[0]  = x_im[0*WIDTH  +: WIDTH];
    assign stage0_in_re[1]  = x_re[8*WIDTH  +: WIDTH];
    assign stage0_in_im[1]  = x_im[8*WIDTH  +: WIDTH];
    assign stage0_in_re[2]  = x_re[4*WIDTH  +: WIDTH];
    assign stage0_in_im[2]  = x_im[4*WIDTH  +: WIDTH];
    assign stage0_in_re[3]  = x_re[12*WIDTH +: WIDTH];
    assign stage0_in_im[3]  = x_im[12*WIDTH +: WIDTH];
    assign stage0_in_re[4]  = x_re[2*WIDTH  +: WIDTH];
    assign stage0_in_im[4]  = x_im[2*WIDTH  +: WIDTH];
    assign stage0_in_re[5]  = x_re[10*WIDTH +: WIDTH];
    assign stage0_in_im[5]  = x_im[10*WIDTH +: WIDTH];
    assign stage0_in_re[6]  = x_re[6*WIDTH  +: WIDTH];
    assign stage0_in_im[6]  = x_im[6*WIDTH  +: WIDTH];
    assign stage0_in_re[7]  = x_re[14*WIDTH +: WIDTH];
    assign stage0_in_im[7]  = x_im[14*WIDTH +: WIDTH];
    assign stage0_in_re[8]  = x_re[1*WIDTH  +: WIDTH];
    assign stage0_in_im[8]  = x_im[1*WIDTH  +: WIDTH];
    assign stage0_in_re[9]  = x_re[9*WIDTH  +: WIDTH];
    assign stage0_in_im[9]  = x_im[9*WIDTH  +: WIDTH];
    assign stage0_in_re[10] = x_re[5*WIDTH  +: WIDTH];
    assign stage0_in_im[10] = x_im[5*WIDTH  +: WIDTH];
    assign stage0_in_re[11] = x_re[13*WIDTH +: WIDTH];
    assign stage0_in_im[11] = x_im[13*WIDTH +: WIDTH];
    assign stage0_in_re[12] = x_re[3*WIDTH  +: WIDTH];
    assign stage0_in_im[12] = x_im[3*WIDTH  +: WIDTH];
    assign stage0_in_re[13] = x_re[11*WIDTH +: WIDTH];
    assign stage0_in_im[13] = x_im[11*WIDTH +: WIDTH];
    assign stage0_in_re[14] = x_re[7*WIDTH  +: WIDTH];
    assign stage0_in_im[14] = x_im[7*WIDTH  +: WIDTH];
    assign stage0_in_re[15] = x_re[15*WIDTH +: WIDTH];
    assign stage0_in_im[15] = x_im[15*WIDTH +: WIDTH];

    genvar i;
    generate
        // 第 1 级：m=2，所有蝶形旋转因子都是 W16^0。
        for (i = 0; i < 8; i = i + 1) begin : gen_stage1
            fft240_bfly_radix2 #(
                .WIDTH(WIDTH),
                .FRAC(FRAC),
                .SCALE_SHIFT(1)
            ) u_bfly (
                .a_re(stage0_in_re[2*i]),
                .a_im(stage0_in_im[2*i]),
                .b_re(stage0_in_re[2*i+1]),
                .b_im(stage0_in_im[2*i+1]),
                .w_re(W16_0_RE),
                .w_im(W16_0_IM),
                .y0_re(stage1_re[2*i]),
                .y0_im(stage1_im[2*i]),
                .y1_re(stage1_re[2*i+1]),
                .y1_im(stage1_im[2*i+1])
            );
        end
    endgenerate

    genvar g2;
    generate
        // 第 2 级：m=4，j=0 使用 W4^0=W16^0，j=1 使用 W4^1=W16^4。
        for (g2 = 0; g2 < 4; g2 = g2 + 1) begin : gen_stage2
            fft240_bfly_radix2 #(.WIDTH(WIDTH), .FRAC(FRAC), .SCALE_SHIFT(1)) u_bfly_j0 (
                .a_re(stage1_re[4*g2]),
                .a_im(stage1_im[4*g2]),
                .b_re(stage1_re[4*g2+2]),
                .b_im(stage1_im[4*g2+2]),
                .w_re(W16_0_RE),
                .w_im(W16_0_IM),
                .y0_re(stage2_re[4*g2]),
                .y0_im(stage2_im[4*g2]),
                .y1_re(stage2_re[4*g2+2]),
                .y1_im(stage2_im[4*g2+2])
            );

            fft240_bfly_radix2 #(.WIDTH(WIDTH), .FRAC(FRAC), .SCALE_SHIFT(1)) u_bfly_j1 (
                .a_re(stage1_re[4*g2+1]),
                .a_im(stage1_im[4*g2+1]),
                .b_re(stage1_re[4*g2+3]),
                .b_im(stage1_im[4*g2+3]),
                .w_re(W16_4_RE),
                .w_im(W16_4_IM),
                .y0_re(stage2_re[4*g2+1]),
                .y0_im(stage2_im[4*g2+1]),
                .y1_re(stage2_re[4*g2+3]),
                .y1_im(stage2_im[4*g2+3])
            );
        end
    endgenerate

    genvar g3;
    generate
        // 第 3 级：m=8，旋转因子 W8^j = W16^(2*j)，j=0..3。
        for (g3 = 0; g3 < 2; g3 = g3 + 1) begin : gen_stage3
            fft240_bfly_radix2 #(.WIDTH(WIDTH), .FRAC(FRAC), .SCALE_SHIFT(1)) u_bfly_j0 (
                .a_re(stage2_re[8*g3]),
                .a_im(stage2_im[8*g3]),
                .b_re(stage2_re[8*g3+4]),
                .b_im(stage2_im[8*g3+4]),
                .w_re(W16_0_RE),
                .w_im(W16_0_IM),
                .y0_re(stage3_re[8*g3]),
                .y0_im(stage3_im[8*g3]),
                .y1_re(stage3_re[8*g3+4]),
                .y1_im(stage3_im[8*g3+4])
            );

            fft240_bfly_radix2 #(.WIDTH(WIDTH), .FRAC(FRAC), .SCALE_SHIFT(1)) u_bfly_j1 (
                .a_re(stage2_re[8*g3+1]),
                .a_im(stage2_im[8*g3+1]),
                .b_re(stage2_re[8*g3+5]),
                .b_im(stage2_im[8*g3+5]),
                .w_re(W16_2_RE),
                .w_im(W16_2_IM),
                .y0_re(stage3_re[8*g3+1]),
                .y0_im(stage3_im[8*g3+1]),
                .y1_re(stage3_re[8*g3+5]),
                .y1_im(stage3_im[8*g3+5])
            );

            fft240_bfly_radix2 #(.WIDTH(WIDTH), .FRAC(FRAC), .SCALE_SHIFT(1)) u_bfly_j2 (
                .a_re(stage2_re[8*g3+2]),
                .a_im(stage2_im[8*g3+2]),
                .b_re(stage2_re[8*g3+6]),
                .b_im(stage2_im[8*g3+6]),
                .w_re(W16_4_RE),
                .w_im(W16_4_IM),
                .y0_re(stage3_re[8*g3+2]),
                .y0_im(stage3_im[8*g3+2]),
                .y1_re(stage3_re[8*g3+6]),
                .y1_im(stage3_im[8*g3+6])
            );

            fft240_bfly_radix2 #(.WIDTH(WIDTH), .FRAC(FRAC), .SCALE_SHIFT(1)) u_bfly_j3 (
                .a_re(stage2_re[8*g3+3]),
                .a_im(stage2_im[8*g3+3]),
                .b_re(stage2_re[8*g3+7]),
                .b_im(stage2_im[8*g3+7]),
                .w_re(W16_6_RE),
                .w_im(W16_6_IM),
                .y0_re(stage3_re[8*g3+3]),
                .y0_im(stage3_im[8*g3+3]),
                .y1_re(stage3_re[8*g3+7]),
                .y1_im(stage3_im[8*g3+7])
            );
        end
    endgenerate

    genvar j4;
    generate
        // 第 4 级：m=16，旋转因子 W16^j，j=0..7。
        for (j4 = 0; j4 < 8; j4 = j4 + 1) begin : gen_stage4
            fft240_bfly_radix2 #(
                .WIDTH(WIDTH),
                .FRAC(FRAC),
                .SCALE_SHIFT(1)
            ) u_bfly (
                .a_re(stage3_re[j4]),
                .a_im(stage3_im[j4]),
                .b_re(stage3_re[j4+8]),
                .b_im(stage3_im[j4+8]),
                .w_re(twiddle_re(j4)),
                .w_im(twiddle_im(j4)),
                .y0_re(stage4_re[j4]),
                .y0_im(stage4_im[j4]),
                .y1_re(stage4_re[j4+8]),
                .y1_im(stage4_im[j4+8])
            );
        end
    endgenerate

    integer p;

    // start 有效时锁存组合 FFT 结果；valid 在同一个时钟沿拉高一个周期。
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid <= 1'b0;
            y_re <= {16*WIDTH{1'b0}};
            y_im <= {16*WIDTH{1'b0}};
        end else begin
            valid <= start;
            if (start) begin
                for (p = 0; p < 16; p = p + 1) begin
                    y_re[p*WIDTH +: WIDTH] <= stage4_re[p];
                    y_im[p*WIDTH +: WIDTH] <= stage4_im[p];
                end
            end
        end
    end

endmodule
