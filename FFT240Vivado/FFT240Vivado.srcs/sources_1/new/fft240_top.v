`timescale 1ns / 1ps

// 240 点 mixed-radix FFT 顶层。
//
// 两级都采用单核时序复用结构：
//   1. 接收并缓存 240 个输入采样。
//   2. 用 1 个 16 点 FFT core 连续处理 15 组数据：
//        A[n15][k16] = FFT16{x[n15 + 15*n16]}, n15=0..14。
//   3. 每组配置 16 路复乘，乘 240 点级间旋转因子并写入行缓存：
//        B[n15][k16] = A[n15][k16] * W240^(n15*k16)。
//   4. 用 1 个 15 点 FFT core 连续处理 16 组数据：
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
    wire fft16_batch_start;
    wire fft15_start;
    wire fft16_done;
    wire fft15_done;

    fft240_ctrl #(
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) u_ctrl (
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(in_valid),
        .fft16_done(fft16_done),
        .fft15_done(fft15_done),
        .in_ready(in_ready),
        .load_addr(load_addr),
        .fft16_start(fft16_batch_start),
        .fft15_start(fft15_start),
        .out_addr(out_addr),
        .out_valid(out_valid),
        .out_last(out_last),
        .busy(busy)
    );

    // 输入帧缓存。A 方案暂时保留寄存器阵列，后续全链路复用时再替换为 RAM。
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

    // 第一级：先把当前 n15 组的 16 个 stride=15 输入锁存到输入寄存器，
    // 再送入唯一的 FFT16 core。输入寄存器隔离了 frame 的 15:1 选择器与
    // FFT16 的四级组合蝶形关键路径；稳态下仍可每拍启动一个新组。
    reg [N16*WIDTH-1:0] fft16_x_re;
    reg [N16*WIDTH-1:0] fft16_x_im;
    reg fft16_input_valid;
    reg [3:0] fft16_input_group;
    reg fft16_load_active;
    reg [3:0] fft16_load_group;

    integer n16_load;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            fft16_x_re <= {N16*WIDTH{1'b0}};
            fft16_x_im <= {N16*WIDTH{1'b0}};
            fft16_input_valid <= 1'b0;
            fft16_input_group <= 4'd0;
            fft16_load_active <= 1'b0;
            fft16_load_group <= 4'd0;
        end else if (fft16_batch_start) begin
            // 先装入 n15=0；下一拍 core 才会看到 input_valid=1。
            for (n16_load = 0; n16_load < N16; n16_load = n16_load + 1) begin
                fft16_x_re[n16_load*WIDTH +: WIDTH] <= frame_re[N15*n16_load];  //预加载第一组，偏置为0，步长为15采样取点
                fft16_x_im[n16_load*WIDTH +: WIDTH] <= frame_im[N15*n16_load];
            end
            fft16_input_valid <= 1'b1;
            fft16_input_group <= 4'd0;
            fft16_load_active <= 1'b1;
            fft16_load_group <= 4'd1;
        end else if (fft16_load_active) begin
            for (n16_load = 0; n16_load < N16; n16_load = n16_load + 1) begin
                fft16_x_re[n16_load*WIDTH +: WIDTH] <=
                    frame_re[fft16_load_group + N15*n16_load];  //后续偏置为fft16_load_group
                fft16_x_im[n16_load*WIDTH +: WIDTH] <=
                    frame_im[fft16_load_group + N15*n16_load];
            end
            fft16_input_valid <= 1'b1;
            fft16_input_group <= fft16_load_group;

            if (fft16_load_group == N15 - 1) begin
                fft16_load_active <= 1'b0;
            end else begin
                fft16_load_group <= fft16_load_group + 1'b1;
            end
        end else begin
            fft16_input_valid <= 1'b0;
        end
    end

    wire [N16*WIDTH-1:0] fft16_y_re;
    wire [N16*WIDTH-1:0] fft16_y_im;
    wire fft16_valid;

    fft16_radix2_core #(
        .WIDTH(WIDTH),
        .FRAC(FRAC)
    ) u_fft16_shared (
        .clk(clk),
        .rst_n(rst_n),
        .start(fft16_input_valid),
        .x_re(fft16_x_re),
        .x_im(fft16_x_im),
        .valid(fft16_valid),
        .y_re(fft16_y_re),
        .y_im(fft16_y_im)
    );

    // 与 FFT16 寄存输出同行的 n15 标签。另一个 posedge 写回块在同一时钟沿
    // 看到的是更新前的 valid/y/tag，三者始终对应同一个已完成组。
    reg [3:0] fft16_output_group;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            fft16_output_group <= 4'd0;
        end else if (fft16_input_valid) begin
            fft16_output_group <= fft16_input_group;
        end
    end

    // 每次只为当前 FFT16 输出组配置 16 路 twiddle 复乘。结果按
    // twiddled_row[n15][k16] 保存，供保留的 16 个并行 FFT15 使用。
    wire [N16*WIDTH-1:0] twiddle_row_re;
    wire [N16*WIDTH-1:0] twiddle_row_im;
    reg [N16*WIDTH-1:0] twiddled_row_re [0:N15-1];
    reg [N16*WIDTH-1:0] twiddled_row_im [0:N15-1];

    genvar k16_t;
    generate
        for (k16_t = 0; k16_t < N16; k16_t = k16_t + 1) begin : gen_shared_twiddle
            localparam [7:0] K16_INDEX = k16_t;
            wire [7:0] group_index_ext;
            wire [7:0] twiddle_index;
            wire signed [WIDTH-1:0] w_re;
            wire signed [WIDTH-1:0] w_im;
            wire signed [WIDTH-1:0] product_re;
            wire signed [WIDTH-1:0] product_im;

            assign group_index_ext = {4'b0000, fft16_output_group};
            assign twiddle_index = group_index_ext * K16_INDEX;

            fft240_twiddle_rom #(
                .WIDTH(WIDTH),
                .FRAC(FRAC)
            ) u_tw_rom (
                .index(twiddle_index),
                .w_re(w_re),
                .w_im(w_im)
            );

            fft240_complex_mult #(
                .WIDTH(WIDTH),
                .FRAC(FRAC)
            ) u_tw_mult (
                .ar(fft16_y_re[k16_t*WIDTH +: WIDTH]),
                .ai(fft16_y_im[k16_t*WIDTH +: WIDTH]),
                .br(w_re),
                .bi(w_im),
                .yr(product_re),
                .yi(product_im)
            );

            assign twiddle_row_re[k16_t*WIDTH +: WIDTH] = product_re;
            assign twiddle_row_im[k16_t*WIDTH +: WIDTH] = product_im;
        end
    endgenerate

    // ------------------------------------------------------------------
    // 对照参考：上面这段 generate 等价于把 16 路完全展开的显式写法。
    // 展开写法每路复乘器与 k16、W240^(n15*k16) 一一对照，最直观；
    // generate 写法则 16 路只写一份模板，改参数不用动 16 处。
    // 下面只保留 k16=0/1 两路作示意，k16=2..15 完全同理：
    //   - twiddle 索引依次为 group_index_ext * 8'd<k>
    //   - 输入位选依次为 fft16_y_re/im[<k>*WIDTH +: WIDTH]
    //   - 例化名/数组下标依次为 _<k>
    // ------------------------------------------------------------------
    //
    // wire [7:0] group_index_ext = {4'b0000, fft16_output_group};
    // wire signed [WIDTH-1:0] tw_w_re [0:N16-1];
    // wire signed [WIDTH-1:0] tw_w_im [0:N16-1];
    // wire signed [WIDTH-1:0] tw_p_re [0:N16-1];
    // wire signed [WIDTH-1:0] tw_p_im [0:N16-1];
    //
    // // ---- k16 = 0 : W240^(n15*0) = 1 ----
    // fft240_twiddle_rom #(.WIDTH(WIDTH), .FRAC(FRAC)) u_tw_rom_0 (
    //     .index(group_index_ext * 8'd0), .w_re(tw_w_re[0]), .w_im(tw_w_im[0]));
    // fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_tw_mult_0 (
    //     .ar(fft16_y_re[0*WIDTH +: WIDTH]), .ai(fft16_y_im[0*WIDTH +: WIDTH]),
    //     .br(tw_w_re[0]), .bi(tw_w_im[0]), .yr(tw_p_re[0]), .yi(tw_p_im[0]));
    // assign twiddle_row_re[0*WIDTH +: WIDTH] = tw_p_re[0];
    // assign twiddle_row_im[0*WIDTH +: WIDTH] = tw_p_im[0];
    //
    // // ---- k16 = 1 : W240^(n15*1) ----
    // fft240_twiddle_rom #(.WIDTH(WIDTH), .FRAC(FRAC)) u_tw_rom_1 (
    //     .index(group_index_ext * 8'd1), .w_re(tw_w_re[1]), .w_im(tw_w_im[1]));
    // fft240_complex_mult #(.WIDTH(WIDTH), .FRAC(FRAC)) u_tw_mult_1 (
    //     .ar(fft16_y_re[1*WIDTH +: WIDTH]), .ai(fft16_y_im[1*WIDTH +: WIDTH]),
    //     .br(tw_w_re[1]), .bi(tw_w_im[1]), .yr(tw_p_re[1]), .yi(tw_p_im[1]));
    // assign twiddle_row_re[1*WIDTH +: WIDTH] = tw_p_re[1];
    // assign twiddle_row_im[1*WIDTH +: WIDTH] = tw_p_im[1];

    always @(posedge clk) begin
        if (fft16_valid) begin
            twiddled_row_re[fft16_output_group] <= twiddle_row_re;
            twiddled_row_im[fft16_output_group] <= twiddle_row_im;
        end
    end

    // 当最后一组结果稳定时通知控制器。该信号所在的下一个上升沿同时完成
    // n15=14 的缓存写入，随后才进入 FFT15_START，避免读取旧的最后一行。
    assign fft16_done = fft16_valid && (fft16_output_group == N15 - 1);

    // 第三级：单个 15 点 mixed-radix FFT core，串行复用 16 次。
    // 与第一级的 FFT16 结构对称：先把当前 k16 组的 15 个输入
    // （B[0..14][k16]，即 twiddled_row 的第 k16 列）锁存进输入寄存器，
    // 再送入唯一的 FFT15 core；稳态下每个时钟拍启动一个 k16。
    reg [N15*WIDTH-1:0] fft15_in_re;
    reg [N15*WIDTH-1:0] fft15_in_im;
    reg fft15_input_valid;
    reg [3:0] fft15_input_group;
    reg fft15_load_active;
    reg [3:0] fft15_load_group;

    integer n15_load;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            fft15_in_re <= {N15*WIDTH{1'b0}};
            fft15_in_im <= {N15*WIDTH{1'b0}};
            fft15_input_valid <= 1'b0;
            fft15_input_group <= 4'd0;
            fft15_load_active <= 1'b0;
            fft15_load_group <= 4'd0;
        end else if (fft15_start) begin
            // 先装入 k16=0；下一拍 core 才会看到 input_valid=1。
            for (n15_load = 0; n15_load < N15; n15_load = n15_load + 1) begin
                fft15_in_re[n15_load*WIDTH +: WIDTH] <= twiddled_row_re[n15_load][0*WIDTH +: WIDTH];
                fft15_in_im[n15_load*WIDTH +: WIDTH] <= twiddled_row_im[n15_load][0*WIDTH +: WIDTH];
            end
            fft15_input_valid <= 1'b1;
            fft15_input_group <= 4'd0;
            fft15_load_active <= 1'b1;
            fft15_load_group <= 4'd1;
        end else if (fft15_load_active) begin
            // 取 twiddled_row 的第 fft15_load_group 列作为下一组输入。
            for (n15_load = 0; n15_load < N15; n15_load = n15_load + 1) begin
                fft15_in_re[n15_load*WIDTH +: WIDTH] <=
                    twiddled_row_re[n15_load][fft15_load_group*WIDTH +: WIDTH];
                fft15_in_im[n15_load*WIDTH +: WIDTH] <=
                    twiddled_row_im[n15_load][fft15_load_group*WIDTH +: WIDTH];
            end
            fft15_input_valid <= 1'b1;
            fft15_input_group <= fft15_load_group;

            if (fft15_load_group == N16 - 1) begin
                fft15_load_active <= 1'b0;
            end else begin
                fft15_load_group <= fft15_load_group + 1'b1;
            end
        end else begin
            fft15_input_valid <= 1'b0;
        end
    end

    wire [N15*WIDTH-1:0] fft15_y_re;
    wire [N15*WIDTH-1:0] fft15_y_im;
    wire fft15_valid;

    fft15_mixed_core #(
        .WIDTH(WIDTH),
        .FRAC(FRAC)
    ) u_fft15_shared (
        .clk(clk),
        .rst_n(rst_n),
        .start(fft15_input_valid),
        .x_re(fft15_in_re),
        .x_im(fft15_in_im),
        .valid(fft15_valid),
        .y_re(fft15_y_re),
        .y_im(fft15_y_im)
    );

    // 与 FFT15 寄存输出同行的 k16 标签，用于把结果写回 natural-order 缓存。
    reg [3:0] fft15_output_group;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            fft15_output_group <= 4'd0;
        end else if (fft15_input_valid) begin
            fft15_output_group <= fft15_input_group;
        end
    end

    // 结果缓存：result[k16 + 16*k15] 即自然频率顺序的 X[k16 + 16*k15]。
    reg signed [WIDTH-1:0] result_re [0:N-1];
    reg signed [WIDTH-1:0] result_im [0:N-1];

    integer k15_w;
    always @(posedge clk) begin
        if (fft15_valid) begin
            for (k15_w = 0; k15_w < N15; k15_w = k15_w + 1) begin
                result_re[fft15_output_group + N16*k15_w] <= fft15_y_re[k15_w*WIDTH +: WIDTH];
                result_im[fft15_output_group + N16*k15_w] <= fft15_y_im[k15_w*WIDTH +: WIDTH];
            end
        end
    end

    // 最后一组结果稳定时通知控制器，之后才进入 OUTPUT。
    assign fft15_done = fft15_valid && (fft15_output_group == N16 - 1);

    assign out_re = result_re[out_addr];
    assign out_im = result_im[out_addr];

endmodule
