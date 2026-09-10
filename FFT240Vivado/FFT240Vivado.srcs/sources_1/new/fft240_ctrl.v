`timescale 1ns / 1ps

// FFT240 顶层控制状态机。
//
// 当前顶层采用分阶段调度结构：
//   1. LOAD：接收 240 个输入采样。
//   2. START_FFT16：启动共享 FFT16 的 15 组时序调度。
//   3. WAIT_FFT16：等待全部 15 组 FFT16/twiddle 结果写回。
//   4. START_FFT15：启动 16 个并行 15 点 mixed-radix FFT core。
//   5. WAIT_FFT15：等待 FFT15 输出有效。
//   6. OUTPUT：按自然频率顺序输出 240 个 FFT 结果。
module fft240_ctrl #(
    parameter N = 240,
    parameter ADDR_WIDTH = 8
) (
    input clk,
    input rst_n,
    input in_valid,
    input fft16_done,
    input fft15_done,
    output in_ready,
    output [ADDR_WIDTH-1:0] load_addr,
    output fft16_start,
    output fft15_start,
    output [ADDR_WIDTH-1:0] out_addr,
    output out_valid,
    output out_last,
    output busy
);

    localparam ST_LOAD        = 3'd0;
    localparam ST_START_FFT16 = 3'd1;
    localparam ST_WAIT_FFT16  = 3'd2;
    localparam ST_START_FFT15 = 3'd3;
    localparam ST_WAIT_FFT15  = 3'd4;
    localparam ST_OUTPUT      = 3'd5;

    reg [2:0] state;
    reg [ADDR_WIDTH-1:0] load_count;
    reg [ADDR_WIDTH-1:0] out_count;

    // load_addr 直接由 load_count 组合产生，保证顶层同一时钟沿写入时使用当前样本地址。
    assign load_addr = load_count;
    assign out_addr = out_count;

    assign in_ready = (state == ST_LOAD);
    assign fft16_start = (state == ST_START_FFT16);
    assign fft15_start = (state == ST_START_FFT15);
    assign out_valid = (state == ST_OUTPUT);
    assign out_last = (state == ST_OUTPUT) && (out_count == N - 1);
    assign busy = (state != ST_LOAD) || (load_count != {ADDR_WIDTH{1'b0}});

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= ST_LOAD;
            load_count <= {ADDR_WIDTH{1'b0}};
            out_count <= {ADDR_WIDTH{1'b0}};
        end else begin
            case (state)
                ST_LOAD: begin
                    out_count <= {ADDR_WIDTH{1'b0}};

                    if (in_valid) begin
                        if (load_count == N - 1) begin
                            load_count <= {ADDR_WIDTH{1'b0}};
                            state <= ST_START_FFT16;
                        end else begin
                            load_count <= load_count + 1'b1;
                        end
                    end
                end

                ST_START_FFT16: begin
                    state <= ST_WAIT_FFT16;
                end

                ST_WAIT_FFT16: begin
                    if (fft16_done) begin
                        state <= ST_START_FFT15;
                    end
                end

                ST_START_FFT15: begin
                    state <= ST_WAIT_FFT15;
                end

                ST_WAIT_FFT15: begin
                    if (fft15_done) begin
                        out_count <= {ADDR_WIDTH{1'b0}};
                        state <= ST_OUTPUT;
                    end
                end

                ST_OUTPUT: begin
                    if (out_count == N - 1) begin
                        out_count <= {ADDR_WIDTH{1'b0}};
                        state <= ST_LOAD;
                    end else begin
                        out_count <= out_count + 1'b1;
                    end
                end

                default: begin
                    state <= ST_LOAD;
                    load_count <= {ADDR_WIDTH{1'b0}};
                    out_count <= {ADDR_WIDTH{1'b0}};
                end
            endcase
        end
    end

endmodule
