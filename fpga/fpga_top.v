module fpga_top #(parameter integer DIV_MAX = 49_999_999) (
    input  wire       CLOCK_50,
    input  wire [1:0] KEY,
    input  wire [9:0] SW,
    output wire [9:0] LEDR,
    output reg  [6:0] HEX0,
    output reg  [6:0] HEX1
);
    reg [25:0] cnt_50m;
    always @(posedge CLOCK_50 or negedge KEY[0]) begin
        if (!KEY[0]) cnt_50m <= 26'd0;
        else cnt_50m <= (cnt_50m == DIV_MAX) ? 26'd0 : cnt_50m + 26'd1;
    end
    wire tick_1hz = (cnt_50m == DIV_MAX);
    wire tick_2hz = (cnt_50m == (DIV_MAX/2)) || (cnt_50m == DIV_MAX);

    wire [2:0] light_a, light_b;
    wire [1:0] light_ped;
    wire [3:0] bcd_tens, bcd_ones;
    wire disp_blank, ind_ext_active, ind_ped_wait;

    traffic_core u_traffic_core (
        .clk(CLOCK_50), .rst_n(KEY[0]), .tick_1hz(tick_1hz), .tick_2hz(tick_2hz),
        .btn_ped(~KEY[1]), .sw_dense_a(SW[0]), .sw_dense_b(SW[1]), .sw_night(SW[9]),
        .light_a(light_a), .light_b(light_b), .light_ped(light_ped),
        .bcd_tens(bcd_tens), .bcd_ones(bcd_ones), .disp_blank(disp_blank),
        .ind_ext_active(ind_ext_active), .ind_ped_wait(ind_ped_wait)
    );

    assign LEDR[2:0] = light_a;
    assign LEDR[5:3] = light_b;
    assign LEDR[7:6] = light_ped;
    assign LEDR[8]   = ind_ext_active;
    assign LEDR[9]   = ind_ped_wait;

    function [6:0] bcd_to_7seg(input [3:0] bcd);
        case (bcd)
            4'd0: bcd_to_7seg = 7'b1000000; 4'd1: bcd_to_7seg = 7'b1111001;
            4'd2: bcd_to_7seg = 7'b0100100; 4'd3: bcd_to_7seg = 7'b0110000;
            4'd4: bcd_to_7seg = 7'b0011001; 4'd5: bcd_to_7seg = 7'b0010010;
            4'd6: bcd_to_7seg = 7'b0000010; 4'd7: bcd_to_7seg = 7'b1111000;
            4'd8: bcd_to_7seg = 7'b0000000; 4'd9: bcd_to_7seg = 7'b0010000;
            default: bcd_to_7seg = 7'b1111111;
        endcase
    endfunction

    always @(*) begin
        if (disp_blank) begin HEX1 = 7'b1111111; HEX0 = 7'b1111111; end
        else begin HEX1 = bcd_to_7seg(bcd_tens); HEX0 = bcd_to_7seg(bcd_ones); end
    end
endmodule

