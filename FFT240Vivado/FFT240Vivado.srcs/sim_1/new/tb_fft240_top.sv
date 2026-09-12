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
    localparam integer EXPECTED_LAST_INPUT_TO_FIRST_OUTPUT = 36;
    localparam integer WATCHDOG_CYCLES = 2000;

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
    integer input_count;
    integer cycle_count;
    integer last_input_cycle;
    integer first_output_cycle;
    integer f_in;
    integer f_out;
    real x_val;
    reg signed [WIDTH-1:0] q_val;
    reg first_output_seen;
    reg frame_done;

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

    initial begin   //产生周期信号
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
            $fwrite(f_in, "%0d,%.12f,%0d,%0d\n", idx, x_val, q_val, 0); //写入量化后的初始值

            @(posedge clk);

            // 下一次调用会在下一个负沿更新数据；valid 保持为 1，
            // 因此可验证 DUT 连续 240 拍接收一帧的能力。
        end
    endtask

    always @(posedge clk) begin
        if (!rst_n) begin
            out_count = 0;
            input_count = 0;
            cycle_count = 0;
            last_input_cycle = -1;
            first_output_cycle = -1;
            first_output_seen = 1'b0;
            frame_done = 1'b0;
        end else begin
            cycle_count = cycle_count + 1;

            if ($isunknown({in_ready, out_valid, out_last, busy})) begin
                $fatal(1, "ERROR: control output contains X/Z at cycle %0d", cycle_count);
            end

            if (in_valid && in_ready) begin
                input_count = input_count + 1;
                if (input_count > N) begin
                    $fatal(1, "ERROR: accepted more than %0d input samples", N);
                end
                if (input_count == N) begin
                    last_input_cycle = cycle_count;
                end
            end

            if ((last_input_cycle >= 0) &&
                (cycle_count > last_input_cycle) &&
                !frame_done) begin
                if (in_ready !== 1'b0 || busy !== 1'b1) begin
                    $fatal(1, "ERROR: ready/busy protocol violation during processing at cycle %0d",
                           cycle_count);
                end
            end

            if (out_last && !out_valid) begin
                $fatal(1, "ERROR: out_last asserted without out_valid at cycle %0d", cycle_count);
            end

            if (out_valid) begin
                if ($isunknown({out_re, out_im})) begin
                    $fatal(1, "ERROR: FFT output contains X/unknown data at index %0d", out_count);
                end

                if (!first_output_seen) begin
                    first_output_seen = 1'b1;
                    first_output_cycle = cycle_count;
                    if (input_count != N) begin
                        $fatal(1, "ERROR: output started after only %0d input samples", input_count);
                    end
                    if ((first_output_cycle - last_input_cycle) !=
                        EXPECTED_LAST_INPUT_TO_FIRST_OUTPUT) begin
                        $fatal(1,
                               "ERROR: last-input to first-output latency=%0d, expected=%0d",
                               first_output_cycle - last_input_cycle,
                               EXPECTED_LAST_INPUT_TO_FIRST_OUTPUT);
                    end
                    $display("FFT240 first output latency: %0d cycles",
                             first_output_cycle - last_input_cycle);
                end

                if (out_last !== (out_count == N - 1)) begin
                    $fatal(1, "ERROR: out_last mismatch at output index %0d", out_count);
                end

                $fwrite(f_out, "%0d,%0d,%0d\n",
                        out_count, $signed(out_re), $signed(out_im)); //保存FFT之后的值
                out_count = out_count + 1;

                if (out_last) begin
                    frame_done = 1'b1;
                    $display("FFT240 output complete. points=%0d, rtl_scale_compensation=%.1f",
                             out_count, RTL_SCALE_COMP);
                end
            end else if (first_output_seen && !frame_done) begin
                $fatal(1, "ERROR: out_valid gap inside output frame at cycle %0d", cycle_count);
            end
        end
    end

    initial begin
        f_in = $fopen("D:/PythonProject/FFT/FFT240Vivado/sim/fft240_input.csv", "w");
        f_out = $fopen("D:/PythonProject/FFT/FFT240Vivado/sim/fft240_rtl_output.csv", "w");

        if (f_in == 0 || f_out == 0) begin
            $fatal(1, "ERROR: failed to open output CSV files.");
        end

        $fwrite(f_in, "index,x_float,x_q14_re,x_q14_im\n");
        $fwrite(f_out, "index,out_q14_re,out_q14_im\n");

        rst_n = 1'b0;
        in_valid = 1'b0;
        in_re = {WIDTH{1'b0}};
        in_im = {WIDTH{1'b0}};
        out_count = 0;
        input_count = 0;
        cycle_count = 0;
        last_input_cycle = -1;
        first_output_cycle = -1;
        first_output_seen = 1'b0;
        frame_done = 1'b0;

        repeat (10) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        repeat (5) @(posedge clk);

        for (n = 0; n < N; n = n + 1) begin
            send_sample(n);
        end

        // 最后一个样本在正沿被 DUT 接收后，到负沿再撤销输入，避免竞争。
        @(negedge clk);
        in_valid = 1'b0;
        in_re = {WIDTH{1'b0}};
        in_im = {WIDTH{1'b0}};

        if (input_count != N) begin
            $fatal(1, "ERROR: accepted input count=%0d, expected=%0d", input_count, N);
        end

        fork
            begin : wait_for_output
                wait (frame_done);
            end
            begin : output_watchdog
                repeat (WATCHDOG_CYCLES) @(posedge clk);
                #1;
                if (!frame_done) begin
                    $fatal(1, "ERROR: FFT240 output timeout after %0d cycles", WATCHDOG_CYCLES);
                end
            end
        join_any
        disable fork;

        if (out_count != N) begin
            $fatal(1, "ERROR: output count=%0d, expected=%0d", out_count, N);
        end

        @(posedge clk);
        #1;
        if (in_ready !== 1'b1 || busy !== 1'b0 ||
            out_valid !== 1'b0 || out_last !== 1'b0) begin
            $fatal(1, "ERROR: DUT did not return to idle after output frame");
        end

        repeat (10) @(posedge clk);

        $fclose(f_in);
        $fclose(f_out);
        $display("Wrote fft240_input.csv and fft240_rtl_output.csv.");
        $finish;
    end

endmodule
