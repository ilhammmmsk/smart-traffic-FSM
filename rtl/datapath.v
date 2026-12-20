// ============================================================================
// Module      : datapath
// Description : Down-Counter 6-bit, Adaptive Green Extension (+5s),
//               Night Blink Generator, & Binary-to-BCD Converter
// ============================================================================

module datapath #(
    parameter [5:0] T_EXT     = 6'd5,
    parameter [5:0] T_ALL_RED = 6'd2
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       tick_1hz,
    input  wire       tick_2hz,

    // Sinyal Kontrol dari FSM
    input  wire       load_timer,
    input  wire [5:0] load_val,
    input  wire       is_green_state,
    input  wire       active_dense,
    input  wire       ped_req_flag,

    // Status & Output ke FSM / Luar
    output wire       timer_zero,
    output reg        blink_state,
    output wire       ind_ext_active,
    output wire [3:0] bcd_tens,
    output wire [3:0] bcd_ones
);

    reg [5:0] timer_val;
    reg       ext_used;

    // Syarat ekstensi waktu hijau:
    // Sedang hijau, belum pernah diperpanjang di siklus ini, jalur padat,
    // tidak ada antrean penyeberang (prioritas ped > dense), dan sisa <= 3 detik.
    wire can_extend = is_green_state &&
                      !ext_used &&
                      active_dense &&
                      !ped_req_flag &&
                      (timer_val <= 6'd3) &&
                      (timer_val > 6'd0);

    // 1. Down-Counter & Green Extension Unit
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            timer_val <= T_ALL_RED;
            ext_used  <= 1'b0;
        end else if (load_timer) begin
            timer_val <= load_val;
            ext_used  <= 1'b0;
        end else if (can_extend) begin
            timer_val <= timer_val + T_EXT - (tick_1hz ? 6'd1 : 6'd0);
            ext_used  <= 1'b1;
        end else if (tick_1hz && (timer_val > 6'd0)) begin
            timer_val <= timer_val - 6'd1;
        end
    end

    assign timer_zero     = (timer_val == 6'd0);
    assign ind_ext_active = is_green_state && ext_used;

    // 2. Pembangkit Kedip 1 Hz untuk Night Mode (Toggle setiap 0,5 detik / tick_2hz)
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            blink_state <= 1'b0;
        end else if (tick_2hz) begin
            blink_state <= ~blink_state;
        end
    end

    // 3. Binary-to-BCD Converter (Mendukung rentang 0 - 29 detik)
    wire [5:0] ones_rem = (timer_val >= 6'd20) ? (timer_val - 6'd20) :
                          (timer_val >= 6'd10) ? (timer_val - 6'd10) : timer_val;

    assign bcd_tens = (timer_val >= 6'd20) ? 4'd2 :
                      (timer_val >= 6'd10) ? 4'd1 : 4'd0;
    assign bcd_ones = ones_rem[3:0];
    wire unused_ones_rem = &{1'b0, ones_rem[5:4]};

endmodule
