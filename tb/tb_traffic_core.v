`timescale 1ns / 1ps
module tb_traffic_core;
    reg clk, rst_n, tick_1hz, tick_2hz, btn_ped, sw_dense_a, sw_dense_b, sw_night;
    wire [2:0] light_a, light_b;
    wire [1:0] light_ped;
    wire [3:0] bcd_tens, bcd_ones;
    wire disp_blank, ind_ext_active, ind_ped_wait;

    traffic_core uut (
        .clk(clk), .rst_n(rst_n), .tick_1hz(tick_1hz), .tick_2hz(tick_2hz),
        .btn_ped(btn_ped), .sw_dense_a(sw_dense_a), .sw_dense_b(sw_dense_b), .sw_night(sw_night),
        .light_a(light_a), .light_b(light_b), .light_ped(light_ped),
        .bcd_tens(bcd_tens), .bcd_ones(bcd_ones), .disp_blank(disp_blank),
        .ind_ext_active(ind_ext_active), .ind_ped_wait(ind_ped_wait)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    reg [4:0] cyc_cnt;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin cyc_cnt <= 0; tick_1hz <= 0; tick_2hz <= 0; end
        else begin
            tick_1hz <= (cyc_cnt == 5'd19);
            tick_2hz <= (cyc_cnt == 5'd9) || (cyc_cnt == 5'd19);
            cyc_cnt  <= (cyc_cnt == 5'd19) ? 5'd0 : cyc_cnt + 5'd1;
        end
    end

    integer err_cnt = 0;
    task wait_clks(input integer n); integer i; begin for (i = 0; i < n; i = i + 1) @(posedge clk); end endtask

    initial begin
        $dumpfile("wave.vcd"); $dumpvars(0, tb_traffic_core);
        rst_n = 0; btn_ped = 0; sw_dense_a = 0; sw_dense_b = 0; sw_night = 0;
        wait_clks(4); rst_n = 1;

        // S1: Normal Mode
        wait_clks(10); if (light_a !== 3'b100 || light_b !== 3'b100) err_cnt = err_cnt + 1;
        wait_clks(40); if (light_a !== 3'b001) err_cnt = err_cnt + 1;
        wait_clks(200); if (light_a !== 3'b010) err_cnt = err_cnt + 1;
        wait_clks(60); if (light_a !== 3'b100 || light_b !== 3'b100) err_cnt = err_cnt + 1;
        wait_clks(40); if (light_b !== 3'b001) err_cnt = err_cnt + 1;
        wait_clks(200); if (light_b !== 3'b010) err_cnt = err_cnt + 1;

        // S2: Adaptive Density (+5s)
        wait(light_a == 3'b001); wait_clks(20); sw_dense_a = 1; wait_clks(25);
        if (ind_ext_active !== 1'b1) err_cnt = err_cnt + 1;
        wait_clks(195); if (light_a !== 3'b001) err_cnt = err_cnt + 1;
        sw_dense_a = 0;

        // S3: Pedestrian Crossing
        wait(light_b == 3'b001); wait_clks(20); btn_ped = 1; wait_clks(15); btn_ped = 0;
        wait_clks(5); if (ind_ped_wait !== 1'b1) err_cnt = err_cnt + 1;
        wait(light_ped == 2'b10); wait_clks(160);

        // S4 & S5: Night Mode + Edge Case Ped saat Night
        wait(light_a == 3'b001); wait_clks(20); sw_night = 1; wait_clks(15);
        if (disp_blank !== 1'b1) err_cnt = err_cnt + 1;
        btn_ped = 1; wait_clks(15); btn_ped = 0; wait_clks(20);
        if (ind_ped_wait !== 1'b0) err_cnt = err_cnt + 1;
        sw_night = 0; wait_clks(15);

        // S6: Reset Tengah Siklus
        wait(light_a == 3'b001); wait_clks(30); rst_n = 0; wait_clks(3); rst_n = 1; wait_clks(2);
        if (light_a !== 3'b100 || light_b !== 3'b100) err_cnt = err_cnt + 1;

        wait_clks(40);
        $display("=== SELESAI: %0d ERROR ===", err_cnt);
        $finish;
    end
endmodule
