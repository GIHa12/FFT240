`timescale 1ns / 1ps

// fft240_top 仿真 testbench。
//
// 输入信号对应 Python:
//   N = 240
//   n = np.arange(N)
//   x = np.sin(2 * np.pi * 10 * n / N) + np.cos(2 * np.pi * 20 * n / N)
//   X_numpy = np.fft.fft(x)
//
// testbench 会把输入和 RTL 输出写到：
//   D:/PythonProject/FFT/FFT240Vivado/sim/fft240_input.csv
//   D:/PythonProject/FFT/FFT240Vivado/sim/fft240_rtl_output.csv
//
// 注意：当前 RTL 总缩放为 1/512。和 numpy.fft.fft 对比时，需要把 RTL 输出乘以 512。
module tb_fft240_top;

    localparam integer WIDTH = 16;
    localparam integer FRAC = 14;
    localparam integer N = 240;
    localparam integer Q_SCALE = 1 << FRAC;
    localparam real PI = 3.14159265358979323846;
    localparam real RTL_SCALE_COMP = 512.0;

    reg clk;
    reg rst_n;
    reg in_valid;
    reg signed [WIDTH-1:0] in_re;
    reg signed [WIDTH-1:0] in_im;

    wire in_ready;
    wire out_valid;
    wire signed [WIDTH-1:0] out_re;
    wire signed [WIDTH-1:0] out_im;
    wire out_last;
    wire busy;

    integer n;
    integer out_count;
    integer f_in;
    integer f_out;
    real x_val;
    reg signed [WIDTH-1:0] q_val;

    fft240_top #(
        .WIDTH(WIDTH),
        .FRAC(FRAC)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(in_valid),
        .in_re(in_re),
        .in_im(in_im),
        .in_ready(in_ready),
        .out_valid(out_valid),
        .out_re(out_re),
        .out_im(out_im),
        .out_last(out_last),
        .busy(busy)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    function automatic real sample_value;
        input integer idx;
        begin
            sample_value = $sin(2.0 * PI * 10.0 * idx / N) +
                           $cos(2.0 * PI * 20.0 * idx / N);
        end
    endfunction

    function automatic signed [WIDTH-1:0] real_to_q214;
        input real value;
        integer scaled;
        begin
            if (value >= 0.0) begin
                scaled = $rtoi(value * Q_SCALE + 0.5);
            end else begin
                scaled = $rtoi(value * Q_SCALE - 0.5);
            end

            // Q2.14 有符号 16 位范围为 [-32768, 32767]。
            if (scaled > 32767) begin
                scaled = 32767;
            end else if (scaled < -32768) begin
                scaled = -32768;
            end

            real_to_q214 = scaled[WIDTH-1:0];
        end
    endfunction

    task automatic send_sample;
        input integer idx;
        begin
            x_val = sample_value(idx);
            q_val = real_to_q214(x_val);

            while (!in_ready) begin
                @(posedge clk);
            end

            // 在负沿驱动输入，保证下一个正沿到来前信号已经稳定。
            @(negedge clk);
            in_valid = 1'b1;
            in_re = q_val;
            in_im = {WIDTH{1'b0}};
            $fwrite(f_in, "%0d,%.12f,%0d,%0d\n", idx, x_val, q_val, 0);

            @(posedge clk);

            // 采样完成后再到负沿撤销，避免和 DUT 的正沿采样产生竞争。
            @(negedge clk);
            in_valid = 1'b0;
            in_re = {WIDTH{1'b0}};
            in_im = {WIDTH{1'b0}};
        end
    endtask

    always @(posedge clk) begin
        if (!rst_n) begin
            out_count <= 0;
        end else if (out_valid) begin
            $fwrite(f_out, "%0d,%0d,%0d\n", out_count, $signed(out_re), $signed(out_im));
            out_count <= out_count + 1;

            if (out_last) begin
                $display("FFT240 output complete. points=%0d, rtl_scale_compensation=%.1f",
                         out_count + 1, RTL_SCALE_COMP);
            end
        end
    end

    initial begin
        f_in = $fopen("D:/PythonProject/FFT/FFT240Vivado/sim/fft240_input.csv", "w");
        f_out = $fopen("D:/PythonProject/FFT/FFT240Vivado/sim/fft240_rtl_output.csv", "w");

        if (f_in == 0 || f_out == 0) begin
            $display("ERROR: failed to open output CSV files.");
            $finish;
        end

        $fwrite(f_in, "index,x_float,x_q14_re,x_q14_im\n");
        $fwrite(f_out, "index,out_q14_re,out_q14_im\n");

        rst_n = 1'b0;
        in_valid = 1'b0;
        in_re = {WIDTH{1'b0}};
        in_im = {WIDTH{1'b0}};
        out_count = 0;

        repeat (10) @(posedge clk);
        rst_n = 1'b1;
        repeat (5) @(posedge clk);

        for (n = 0; n < N; n = n + 1) begin
            send_sample(n);
        end

        repeat (1) @(posedge clk);
        #1;
        $display("DEBUG after LOAD: frame[0]=%0d frame[1]=%0d frame[239]=%0d",
                 dut.frame_re[0], dut.frame_re[1], dut.frame_re[239]);

        repeat (1) @(posedge clk);
        #1;
        $display("DEBUG after FFT16: fft16_y[0][0]=%0d fft16_y[0][1]=%0d fft16_y[14][15]=%0d",
                 dut.fft16_y_re[0][0*WIDTH +: WIDTH],
                 dut.fft16_y_re[0][1*WIDTH +: WIDTH],
                 dut.fft16_y_re[14][15*WIDTH +: WIDTH]);
        $display("DEBUG after FFT16/twiddle: twiddled[0]=%0d twiddled[1]=%0d fft15_x[0][0]=%0d fft15_x[10][0]=%0d",
                 dut.twiddled_re[0],
                 dut.twiddled_re[1],
                 dut.fft15_x_re[0][0*WIDTH +: WIDTH],
                 dut.fft15_x_re[10][0*WIDTH +: WIDTH]);

        repeat (1) @(posedge clk);
        #1;
        $display("DEBUG after FFT15: fft15_y[0][0]=%0d fft15_y[10][0]=%0d fft15_y[15][0]=%0d",
                 dut.fft15_y_re[0][0*WIDTH +: WIDTH],
                 dut.fft15_y_re[10][0*WIDTH +: WIDTH],
                 dut.fft15_y_re[15][0*WIDTH +: WIDTH]);
        $display("DEBUG FFT15 internals: part0=%0d tw0=%0d out0=%0d",
                 dut.gen_fft15_group[0].u_fft15.part_re[0],
                 dut.gen_fft15_group[0].u_fft15.tw_re[0],
                 dut.gen_fft15_group[0].u_fft15.out_re[0]);
        $display("DEBUG final bins: X[0]=%0d+j%0d X[2]=%0d+j%0d X[10]=%0d+j%0d X[20]=%0d+j%0d X[220]=%0d+j%0d X[230]=%0d+j%0d",
                 $signed(dut.final_re_bus[0*WIDTH +: WIDTH]),
                 $signed(dut.final_im_bus[0*WIDTH +: WIDTH]),
                 $signed(dut.final_re_bus[2*WIDTH +: WIDTH]),
                 $signed(dut.final_im_bus[2*WIDTH +: WIDTH]),
                 $signed(dut.final_re_bus[10*WIDTH +: WIDTH]),
                 $signed(dut.final_im_bus[10*WIDTH +: WIDTH]),
                 $signed(dut.final_re_bus[20*WIDTH +: WIDTH]),
                 $signed(dut.final_im_bus[20*WIDTH +: WIDTH]),
                 $signed(dut.final_re_bus[220*WIDTH +: WIDTH]),
                 $signed(dut.final_im_bus[220*WIDTH +: WIDTH]),
                 $signed(dut.final_re_bus[230*WIDTH +: WIDTH]),
                 $signed(dut.final_im_bus[230*WIDTH +: WIDTH]));
        $display("DEBUG fft15 groups: g0_y0=%0d g2_y0=%0d g10_y0=%0d g4_y1=%0d g10_y13=%0d g6_y14=%0d",
                 dut.fft15_y_re[0][0*WIDTH +: WIDTH],
                 dut.fft15_y_re[2][0*WIDTH +: WIDTH],
                 dut.fft15_y_re[10][0*WIDTH +: WIDTH],
                 dut.fft15_y_re[4][1*WIDTH +: WIDTH],
                 dut.fft15_y_re[10][13*WIDTH +: WIDTH],
                 dut.fft15_y_re[6][14*WIDTH +: WIDTH]);

        wait (out_last);
        repeat (10) @(posedge clk);

        $fclose(f_in);
        $fclose(f_out);
        $display("Wrote fft240_input.csv and fft240_rtl_output.csv.");
        $finish;
    end

endmodule
