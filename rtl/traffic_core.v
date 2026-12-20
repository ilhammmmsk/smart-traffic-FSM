// ============================================================================
// Module      : traffic_core
// Description : Top-Level Vendor-Free Portable Core untuk Smart Traffic Light
//               Controller Multi-Mode Berbasis FSM
// Author      : Ilham Surya Kusuma (Role 1 - RTL Designer & System Architect)
// ============================================================================

module traffic_core #(
    parameter [5:0] T_GREEN   = 6'd10,
    parameter [5:0] T_EXT     = 6'd5,
    parameter [5:0] T_YELLOW  = 6'd3,
    parameter [5:0] T_ALL_RED = 6'd2,
    parameter [5:0] T_PED     = 6'd8
)(
    // Clock & Reset
    input  wire       clk,
    input  wire       rst_n,

    // Timebase Ticks
    input  wire       tick_1hz,
    input  wire       tick_2hz,

    // Input Kontrol & Sensor
    input  wire       btn_ped,
    input  wire       sw_dense_a,
    input  wire       sw_dense_b,
    input  wire       sw_night,

    // Output Aktuator Lampu
    output wire [2:0] light_a,        // [2]=Merah, [1]=Kuning, [0]=Hijau
    output wire [2:0] light_b,        // [2]=Merah, [1]=Kuning, [0]=Hijau
    output wire [1:0] light_ped,      // [1]=Hijau, [0]=Merah

    // Output Penampil Waktu & Indikator Status
    output wire [3:0] bcd_tens,
    output wire [3:0] bcd_ones,
    output wire       disp_blank,
    output wire       ind_ext_active,
    output wire       ind_ped_wait
);

    // Internal Interconnect Wires
    wire       ped_req_flag;
    wire       sw_dense_a_sync;
    wire       sw_dense_b_sync;
    wire       sw_night_sync;

    wire       clear_ped;
    wire       load_timer; 
    wire [5:0] load_val;
    wire       is_green_state;
    wire       active_dense;
    wire       timer_zero;
    wire       blink_state;

    // 1. Input Synchronizer, Debouncer, & Pedestrian Request Queue
    input_sync_debounce #(
        .DEBOUNCE_MAX(4'd8)
    ) u_input_sync (
        .clk             (clk),
        .rst_n           (rst_n),
        .btn_ped_raw     (btn_ped),
        .sw_dense_a_raw  (sw_dense_a),
        .sw_dense_b_raw  (sw_dense_b),
        .sw_night_raw    (sw_night),
        .clear_ped       (clear_ped),
        .ped_req_flag    (ped_req_flag),
        .sw_dense_a_sync (sw_dense_a_sync),
        .sw_dense_b_sync (sw_dense_b_sync),
        .sw_night_sync   (sw_night_sync)
    );

    // 2. FSM Controller (Control Path & Priority Arbiter)
    fsm_controller #(
        .T_GREEN   (T_GREEN),
        .T_YELLOW  (T_YELLOW),
        .T_ALL_RED (T_ALL_RED),
        .T_PED     (T_PED)
    ) u_fsm_ctrl (
        .clk            (clk),
        .rst_n          (rst_n),
        .sw_night       (sw_night_sync),
        .ped_req_flag   (ped_req_flag),
        .sw_dense_a     (sw_dense_a_sync),
        .sw_dense_b     (sw_dense_b_sync),
        .timer_zero     (timer_zero),
        .blink_state    (blink_state),
        .load_timer     (load_timer),
        .load_val       (load_val),
        .is_green_state (is_green_state),
        .active_dense   (active_dense),
        .clear_ped      (clear_ped),
        .light_a        (light_a),
        .light_b        (light_b),
        .light_ped      (light_ped),
        .disp_blank     (disp_blank),
        .ind_ped_wait   (ind_ped_wait)
    );

    // 3. Datapath (Timer, Green Extension Unit, & Binary-to-BCD)
    datapath #(
        .T_EXT     (T_EXT),
        .T_ALL_RED (T_ALL_RED)
    ) u_datapath (
        .clk            (clk),
        .rst_n          (rst_n),
        .tick_1hz       (tick_1hz),
        .tick_2hz       (tick_2hz),
        .load_timer     (load_timer),
        .load_val       (load_val),
        .is_green_state (is_green_state),
        .active_dense   (active_dense),
        .ped_req_flag   (ped_req_flag),
        .timer_zero     (timer_zero),
        .blink_state    (blink_state),
        .ind_ext_active (ind_ext_active),
        .bcd_tens       (bcd_tens),
        .bcd_ones       (bcd_ones)
    );

endmodule
