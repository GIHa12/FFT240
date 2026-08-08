`timescale 1ns / 1ps

// 240 点 mixed-radix FFT 顶层。
//
// 当前实现采用并行验证结构，便于先验证 240 点混合基 FFT 的地址关系和数值正确性：
//   1. 接收并缓存 240 个输入采样。
//   2. 15 组 16 点 FFT：
//        A[n15][k16] = FFT16{x[n15 + 15*n16]}, n15=0..14。
//   3. 乘 240 点级间旋转因子：
//        B[n15][k16] = A[n15][k16] * W240^(n15*k16)。
//   4. 16 组 15 点 FFT：
//        对每个 k16，FFT15{B[0..14][k16]}。
//   5. 输出自然频率顺序：
//        X[k16 + 16*k15]。
//
// 缩放说明：
//   fft16_radix2_core 整体缩放 1/16，fft15_mixed_core 整体缩放 1/32，
//   因此本顶层输出相对标准 FFT 结果整体缩放为 1/512。
module fft240_top #(
    parameter WIDTH = 16,
    parameter FRAC  = 14
) (
    input clk,
    input rst_n,
    input in_valid,
    input signed [WIDTH-1:0] in_re,
    input signed [WIDTH-1:0] in_im,
    output in_ready,
    output out_valid,
    output signed [WIDTH-1:0] out_re,
    output signed [WIDTH-1:0] out_im,
    output out_last,
    output busy
);

    localparam N = 240;
    localparam N15 = 15;
    localparam N16 = 16;
    localparam ADDR_WIDTH = 8;

    wire [ADDR_WIDTH-1:0] load_addr;
    wire [ADDR_WIDTH-1:0] out_addr;
    wire fft16_start;
    wire fft15_start;

    fft240_ctrl #(
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) u_ctrl (
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(in_valid),
        .in_ready(in_ready),
        .load_addr(load_addr),
        .fft16_start(fft16_start),
        .fft15_start(fft15_start),
        .out_addr(out_addr),
        .out_valid(out_valid),
        .out_last(out_last),
        .busy(busy)
    );

    // 输入帧缓存。当前并行验证结构直接用寄存器阵列保存一帧 240 点数据。
    reg signed [WIDTH-1:0] frame_re [0:N-1];
    reg signed [WIDTH-1:0] frame_im [0:N-1];

    wire input_fire = in_valid && in_ready;

    integer rst_i;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (rst_i = 0; rst_i < N; rst_i = rst_i + 1) begin
                frame_re[rst_i] <= {WIDTH{1'b0}};
                frame_im[rst_i] <= {WIDTH{1'b0}};
            end
        end else if (input_fire) begin
            frame_re[load_addr] <= in_re;
            frame_im[load_addr] <= in_im;
        end
    end

    // 第一级：15 个 16 点 FFT core。
    wire [N16*WIDTH-1:0] fft16_x_re [0:N15-1];
    wire [N16*WIDTH-1:0] fft16_x_im [0:N15-1];
    wire [N16*WIDTH-1:0] fft16_y_re [0:N15-1];
    wire [N16*WIDTH-1:0] fft16_y_im [0:N15-1];
    wire fft16_valid [0:N15-1];

    genvar n15_a;
    genvar n16_a;
    generate
        for (n15_a = 0; n15_a < N15; n15_a = n15_a + 1) begin : gen_fft16_group
            for (n16_a = 0; n16_a < N16; n16_a = n16_a + 1) begin : gen_fft16_pack
                // 第一级 16 点 FFT 的输入为 stride=15 的采样序列。
                assign fft16_x_re[n15_a][n16_a*WIDTH +: WIDTH] = frame_re[n15_a + N15*n16_a];
                assign fft16_x_im[n15_a][n16_a*WIDTH +: WIDTH] = frame_im[n15_a + N15*n16_a];
            end

            fft16_radix2_core #(
                .WIDTH(WIDTH),
                .FRAC(FRAC)
            ) u_fft16 (
                .clk(clk),
                .rst_n(rst_n),
                .start(fft16_start),
                .x_re(fft16_x_re[n15_a]),
                .x_im(fft16_x_im[n15_a]),
                .valid(fft16_valid[n15_a]),
                .y_re(fft16_y_re[n15_a]),
                .y_im(fft16_y_im[n15_a])
            );
        end
    endgenerate

    // 第二步：乘 W240^(n15*k16) 级间旋转因子。
    wire signed [WIDTH-1:0] twiddled_re [0:N-1];
    wire signed [WIDTH-1:0] twiddled_im [0:N-1];

    genvar n15_t;
    genvar k16_t;
    generate
        for (n15_t = 0; n15_t < N15; n15_t = n15_t + 1) begin : gen_twiddle_row
            for (k16_t = 0; k16_t < N16; k16_t = k16_t + 1) begin : gen_twiddle_col
                localparam [7:0] TW_ADDR = n15_t * k16_t;

                wire signed [WIDTH-1:0] w_re;
                wire signed [WIDTH-1:0] w_im;

                fft240_twiddle_rom #(
                    .WIDTH(WIDTH),
                    .FRAC(FRAC)
                ) u_tw_rom (
                    .index(TW_ADDR),
                    .w_re(w_re),
                    .w_im(w_im)
                );

                fft240_complex_mult #(
                    .WIDTH(WIDTH),
                    .FRAC(FRAC)
                ) u_tw_mult (
                    .ar(fft16_y_re[n15_t][k16_t*WIDTH +: WIDTH]),
                    .ai(fft16_y_im[n15_t][k16_t*WIDTH +: WIDTH]),
                    .br(w_re),
                    .bi(w_im),
                    .yr(twiddled_re[n15_t*N16 + k16_t]),
                    .yi(twiddled_im[n15_t*N16 + k16_t])
                );
            end
        end
    endgenerate

    // 第三级：16 个 15 点 mixed-radix FFT core。
    wire [N15*WIDTH-1:0] fft15_x_re [0:N16-1];
    wire [N15*WIDTH-1:0] fft15_x_im [0:N16-1];
    wire [N15*WIDTH-1:0] fft15_y_re [0:N16-1];
    wire [N15*WIDTH-1:0] fft15_y_im [0:N16-1];
    wire fft15_valid [0:N16-1];

    genvar k16_b;
    genvar n15_b;
    generate
        for (k16_b = 0; k16_b < N16; k16_b = k16_b + 1) begin : gen_fft15_group
            for (n15_b = 0; n15_b < N15; n15_b = n15_b + 1) begin : gen_fft15_pack
                // 每个 15 点 FFT 处理固定 k16 下的 B[0..14][k16]。
                assign fft15_x_re[k16_b][n15_b*WIDTH +: WIDTH] = twiddled_re[n15_b*N16 + k16_b];
                assign fft15_x_im[k16_b][n15_b*WIDTH +: WIDTH] = twiddled_im[n15_b*N16 + k16_b];
            end

            fft15_mixed_core #(
                .WIDTH(WIDTH),
                .FRAC(FRAC)
            ) u_fft15 (
                .clk(clk),
                .rst_n(rst_n),
                .start(fft15_start),
                .x_re(fft15_x_re[k16_b]),
                .x_im(fft15_x_im[k16_b]),
                .valid(fft15_valid[k16_b]),
                .y_re(fft15_y_re[k16_b]),
                .y_im(fft15_y_im[k16_b])
            );
        end
    endgenerate

    // 把 16 组 FFT15 输出重排成自然频率顺序 X[k16 + 16*k15]。
    wire [N*WIDTH-1:0] final_re_bus;
    wire [N*WIDTH-1:0] final_im_bus;

    genvar k16_o;
    genvar k15_o;
    generate
        for (k16_o = 0; k16_o < N16; k16_o = k16_o + 1) begin : gen_output_k16
            for (k15_o = 0; k15_o < N15; k15_o = k15_o + 1) begin : gen_output_k15
                assign final_re_bus[(k16_o + N16*k15_o)*WIDTH +: WIDTH] =
                    fft15_y_re[k16_o][k15_o*WIDTH +: WIDTH];
                assign final_im_bus[(k16_o + N16*k15_o)*WIDTH +: WIDTH] =
                    fft15_y_im[k16_o][k15_o*WIDTH +: WIDTH];
            end
        end
    endgenerate

    assign out_re = final_re_bus[out_addr*WIDTH +: WIDTH];
    assign out_im = final_im_bus[out_addr*WIDTH +: WIDTH];

endmodule
