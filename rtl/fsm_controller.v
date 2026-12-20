// ============================================================================
// Module      : fsm_controller
// Description : 8-State Finite State Machine dengan Priority Arbiter
//               (Night > Pedestrian > Density > Normal)
// ============================================================================

module fsm_controller #(
    parameter [5:0] T_GREEN   = 6'd10,
    parameter [5:0] T_YELLOW  = 6'd3,
    parameter [5:0] T_ALL_RED = 6'd2,
    parameter [5:0] T_PED     = 6'd8
)(
    input  wire       clk,
    input  wire       rst_n,

    // Input Status dari Synchronizer & Datapath
    input  wire       sw_night,
    input  wire       ped_req_flag,
    input  wire       sw_dense_a,
    input  wire       sw_dense_b,
    input  wire       timer_zero,
    input  wire       blink_state,

    // Sinyal Kontrol ke Datapath & Synchronizer
    output wire       load_timer,
    output reg  [5:0] load_val,
    output wire       is_green_state,
    output wire       active_dense,
    output wire       clear_ped,

    // Output Lampu & Status Penampil
    output reg  [2:0] light_a,        // [2]=Merah, [1]=Kuning, [0]=Hijau
    output reg  [2:0] light_b,        // [2]=Merah, [1]=Kuning, [0]=Hijau
    output reg  [1:0] light_ped,      // [1]=Hijau, [0]=Merah
    output wire       disp_blank,
    output wire       ind_ped_wait
);

    // Definisi 8 State FSM
    localparam [2:0] S0_INIT_SAFE   = 3'd0,
                     S1_A_GREEN     = 3'd1,
                     S2_A_YELLOW    = 3'd2,
                     S3_ALL_RED_1   = 3'd3,
                     S4_B_GREEN     = 3'd4,
                     S5_B_YELLOW    = 3'd5,
                     S6_PED_CROSS   = 3'd6,
                     S7_NIGHT_FLASH = 3'd7;

    reg [2:0] state;
    reg [2:0] next_state;

    // ------------------------------------------------------------------------
    // Block 1: State Register (Sequential)
    // ------------------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            state <= S0_INIT_SAFE;
        else
            state <= next_state;
    end

    // ------------------------------------------------------------------------
    // Block 2: Next-State & Timer Load Logic (Combinational - Bebas Latch)
    // ------------------------------------------------------------------------
    always @(*) begin
        next_state = state;
        load_val   = T_ALL_RED;

        // Prioritas 1: Night Mode (Global Override)
        if (sw_night) begin
            next_state = S7_NIGHT_FLASH;
            load_val   = T_ALL_RED;
        end else begin
            case (state)
                S0_INIT_SAFE: begin
                    load_val = T_GREEN;
                    if (timer_zero)
                        next_state = S1_A_GREEN;
                end

                S1_A_GREEN: begin
                    load_val = T_YELLOW;
                    if (timer_zero)
                        next_state = S2_A_YELLOW;
                end

                S2_A_YELLOW: begin
                    load_val = T_ALL_RED;
                    if (timer_zero)
                        next_state = S3_ALL_RED_1;
                end

                S3_ALL_RED_1: begin
                    // Prioritas 2: Cek antrean penyeberang sebelum Jalur B hijau
                    if (ped_req_flag) begin
                        load_val   = T_PED;
                        if (timer_zero)
                            next_state = S6_PED_CROSS;
                    end else begin
                        load_val   = T_GREEN;
                        if (timer_zero)
                            next_state = S4_B_GREEN;
                    end
                end

                S6_PED_CROSS: begin
                    load_val = T_GREEN;
                    if (timer_zero)
                        next_state = S4_B_GREEN;
                end

                S4_B_GREEN: begin
                    load_val = T_YELLOW;
                    if (timer_zero)
                        next_state = S5_B_YELLOW;
                end

                S5_B_YELLOW: begin
                    load_val = T_ALL_RED;
                    if (timer_zero)
                        next_state = S0_INIT_SAFE;
                end

                S7_NIGHT_FLASH: begin
                    // Keluar dari Night Mode kembali aman ke S0_INIT_SAFE (All-Red)
                    next_state = S0_INIT_SAFE;
                    load_val   = T_ALL_RED;
                end

                default: begin
                    next_state = S0_INIT_SAFE;
                    load_val   = T_ALL_RED;
                end
            endcase
        end
    end

    assign load_timer = (next_state != state);

    // ------------------------------------------------------------------------
    // Block 3: Output Logic (Combinational - Bebas Latch)
    // ------------------------------------------------------------------------
    always @(*) begin
        light_a   = 3'b100; // Default: Merah
        light_b   = 3'b100; // Default: Merah
        light_ped = 2'b01;  // Default: Merah

        case (state)
            S0_INIT_SAFE: begin
                light_a   = 3'b100;
                light_b   = 3'b100;
                light_ped = 2'b01;
            end

            S1_A_GREEN: begin
                light_a   = 3'b001; // Jalur A Hijau
                light_b   = 3'b100;
                light_ped = 2'b01;
            end

            S2_A_YELLOW: begin
                light_a   = 3'b010; // Jalur A Kuning
                light_b   = 3'b100;
                light_ped = 2'b01;
            end

            S3_ALL_RED_1: begin
                light_a   = 3'b100;
                light_b   = 3'b100;
                light_ped = 2'b01;
            end

            S4_B_GREEN: begin
                light_a   = 3'b100;
                light_b   = 3'b001; // Jalur B Hijau
                light_ped = 2'b01;
            end

            S5_B_YELLOW: begin
                light_a   = 3'b100;
                light_b   = 3'b010; // Jalur B Kuning
                light_ped = 2'b01;
            end

            S6_PED_CROSS: begin
                light_a   = 3'b100;
                light_b   = 3'b100;
                light_ped = 2'b10;  // Penyeberang Hijau
            end

            S7_NIGHT_FLASH: begin
                light_a   = blink_state ? 3'b010 : 3'b000; // Kuning berkedip 1 Hz
                light_b   = blink_state ? 3'b010 : 3'b000; // Kuning berkedip 1 Hz
                light_ped = 2'b01;
            end

            default: begin
                light_a   = 3'b100;
                light_b   = 3'b100;
                light_ped = 2'b01;
            end
        endcase
    end

    assign is_green_state = (state == S1_A_GREEN) || (state == S4_B_GREEN);
    assign active_dense   = (state == S1_A_GREEN) ? sw_dense_a :
                            (state == S4_B_GREEN) ? sw_dense_b : 1'b0;
    assign clear_ped      = (state == S6_PED_CROSS);
    assign disp_blank     = (state == S7_NIGHT_FLASH);
    assign ind_ped_wait   = ped_req_flag;

endmodule
