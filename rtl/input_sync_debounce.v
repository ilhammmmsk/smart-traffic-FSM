// ============================================================================
// Module      : input_sync_debounce
// Description : 2-Stage FF Synchronizer, Push-Button Debouncer, & Pedestrian
//               Request Queue Flag (100% Vendor-Free)
// ============================================================================

module input_sync_debounce #(
    parameter [3:0] DEBOUNCE_MAX = 4'd8
)(
    input  wire clk,
    input  wire rst_n,

    // Raw Asynchronous Inputs
    input  wire btn_ped_raw,
    input  wire sw_dense_a_raw,
    input  wire sw_dense_b_raw,
    input  wire sw_night_raw,

    // Control dari FSM
    input  wire clear_ped,

    // Synchronized & Clean Outputs
    output reg  ped_req_flag,
    output wire sw_dense_a_sync,
    output wire sw_dense_b_sync,
    output wire sw_night_sync
);

    // 1. 2-Stage Flip-Flop Synchronizer (Mencegah Metastability)
    reg [1:0] sync_btn;
    reg [1:0] sync_dense_a;
    reg [1:0] sync_dense_b;
    reg [1:0] sync_night;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sync_btn     <= 2'b00;
            sync_dense_a <= 2'b00;
            sync_dense_b <= 2'b00;
            sync_night   <= 2'b00;
        end else begin
            sync_btn     <= {sync_btn[0],     btn_ped_raw};
            sync_dense_a <= {sync_dense_a[0], sw_dense_a_raw};
            sync_dense_b <= {sync_dense_b[0], sw_dense_b_raw};
            sync_night   <= {sync_night[0],   sw_night_raw};
        end
    end

    assign sw_dense_a_sync = sync_dense_a[1];
    assign sw_dense_b_sync = sync_dense_b[1];
    assign sw_night_sync   = sync_night[1];

    // 2. Debouncer untuk Tombol Penyeberang (btn_ped)
    reg [3:0] db_cnt;
    reg       btn_clean;
    reg       btn_clean_d;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            db_cnt    <= 4'd0;
            btn_clean <= 1'b0;
        end else if (sw_night_sync && sync_btn[1]) begin
            // Serap penekanan saat Night Mode ke state debounce tanpa
            // mengantrekannya. Wajib ada pelepasan valid sebelum edge baru.
            db_cnt    <= 4'd0;
            btn_clean <= 1'b1;
        end else begin
            if (sync_btn[1] == btn_clean) begin
                db_cnt <= 4'd0;
            end else begin
                if (db_cnt == DEBOUNCE_MAX) begin
                    btn_clean <= sync_btn[1];
                    db_cnt    <= 4'd0;
                end else begin
                    db_cnt <= db_cnt + 4'd1;
                end
            end
        end
    end

    // 3. Deteksi Rising-Edge & Latch Antrean Penyeberang (ped_req_flag)
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            btn_clean_d <= 1'b0;
        else if (sw_night_sync && sync_btn[1])
            // Serap edge yang diblokir agar tidak muncul setelah Night Mode.
            btn_clean_d <= 1'b1;
        else
            btn_clean_d <= btn_clean;
    end

    wire btn_ped_pulse = btn_clean & ~btn_clean_d;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ped_req_flag <= 1'b0;
        end else if (sw_night_sync || clear_ped) begin
            ped_req_flag <= 1'b0;
        end else if (btn_ped_pulse) begin
            ped_req_flag <= 1'b1;
        end
    end

endmodule
