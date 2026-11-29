//
// Copyright 2015 Ettus Research, a National Instruments Company
//
// SPDX-License-Identifier: LGPL-3.0-or-later
//

module b205_ref_pll(
    input reset,
    input clk,      // 200 MHz sample clock
    input refclk,   // 40 MHz reference clock
    input ref,      // PPS or 10 MHz external reference
    output reg lpps,
    output wire is10meg,
    output reg locked,

    // SPI lines to VCTCXO DAC (DAC5311)
    output sclk,
    output mosi,
    output sync_n
    );

    // Base parameters
    localparam SAMPLE_CLOCK_FREQ=200_000_000;
    localparam REF_FREQ_PPS=1;
    localparam REF_FREQ_10MHZ=10_000_000;
    localparam REF_CLK_FREQ=40_000_000;
    localparam PFD_FREQ_PPS=1;
    localparam PFD_FREQ_10MHZ=10;

    // Lock detection parameters
    localparam LOCK_TOLERANCE_PPM=1;
    localparam LOCK_MARGIN_PPS=(SAMPLE_CLOCK_FREQ/PFD_FREQ_PPS)*LOCK_TOLERANCE_PPM/1_000_000;
    localparam LOCK_MARGIN_10MHZ=(SAMPLE_CLOCK_FREQ/PFD_FREQ_10MHZ)*LOCK_TOLERANCE_PPM/1_000_000;

    // Reference frequency detection parameters
    // 1 PPS: +/-5 ppm over 200,000,000 sample ticks.
    // 10 MHz: single-cycle sanity check (18..22 ticks) combined with a 100,000-edge
    //         (10 ms = 2,000,000 ticks) validator accepting +/-50 ppm so unlocked
    //         VCTCXO drift is tolerated while non-10 MHz clocks/noise are rejected.
    localparam REF_PERIOD_PPS=SAMPLE_CLOCK_FREQ/REF_FREQ_PPS;
    localparam REF_PERIOD_PPS_MIN=REF_PERIOD_PPS-(REF_PERIOD_PPS*5/1_000_000)-1;
    localparam REF_PERIOD_PPS_MAX=REF_PERIOD_PPS+(REF_PERIOD_PPS*5/1_000_000)+1;
    localparam [27:0] REF_PERIOD_10MHZ_EDGE_MIN = 28'd18;
    localparam [27:0] REF_PERIOD_10MHZ_EDGE_MAX = 28'd22;
    localparam [27:0] REF_PERIOD_10MHZ_TIMEOUT  = 28'd30;
    localparam [16:0] REF_10MHZ_WIN_EDGES       = 17'd100_000;
    localparam [21:0] REF_10MHZ_WIN_TICKS_MIN   = 22'd1_999_900; // -50 ppm
    localparam [21:0] REF_10MHZ_WIN_TICKS_MAX   = 22'd2_000_100; // +50 ppm

    // R divider parameters
    localparam RDIV_PPS=REF_FREQ_PPS/PFD_FREQ_PPS;
    localparam RDIV_10MHZ=REF_FREQ_10MHZ/PFD_FREQ_10MHZ;

    // N divider parameters (refclk is divided by 2)
    localparam NDIV_PPS=REF_CLK_FREQ/2/PFD_FREQ_PPS;
    localparam NDIV_10MHZ=REF_CLK_FREQ/2/PFD_FREQ_10MHZ;

    // PFD parameters
    localparam PFD_PERIOD_PPS=SAMPLE_CLOCK_FREQ/PFD_FREQ_PPS;
    localparam PFD_PERIOD_10MHZ=SAMPLE_CLOCK_FREQ/PFD_FREQ_10MHZ;

    // Local PPS generator (1 Hz, ~25% duty cycle) aligned to external 1 PPS when locked to PPS
    reg [27:0] lcnt, nxt_lcnt;
    wire recycle = (28'd199_999_999 == lcnt);

    always @(posedge clk) begin
        if (reset) begin
            lcnt <= 28'd0;
            lpps <= 1'b0;
        end else begin
            lcnt <= nxt_lcnt;
            lpps <= (lcnt > 28'd150_000_000);
        end
    end

    // Initial divide by 2 for 40 MHz clock (since refclk cannot be sampled directly at 40 MHz)
    reg refclk_div = 1'b0;
    always @(posedge refclk) begin
        refclk_div <= ~refclk_div;
    end

    // Synchronize reference and divided refclk into 200 MHz sample clock domain
    (* ASYNC_REG = "TRUE" *) reg [3:0] refsmp;
    reg [3:0] refclksmp;
    always @(posedge clk) begin
        if (reset) begin
            refsmp    <= 4'b0;
            refclksmp <= 4'b0;
        end else begin
            refsmp    <= {refsmp[2:0], ref};
            refclksmp <= {refclksmp[2:0], refclk_div};
        end
    end

    // Rising edge detection
    wire ref_rising    = (refsmp[3:2] == 2'b01);
    wire refclk_rising = (refclksmp[3:2] == 2'b01);

    // Reference frequency detection (1 PPS and multi-cycle validated 10 MHz)
    reg [27:0] refcnt;
    reg        ref_detected;
    reg        ref_is_10M;
    reg        ref_is_pps;
    reg [16:0] fast_edge_cnt;
    reg [21:0] fast_win_cnt;
    wire       valid_ref = ref_is_10M | ref_is_pps;
    assign     is10meg   = ref_is_10M;

    always @(posedge clk) begin
        if (reset) begin
            refcnt        <= 28'd0;
            ref_detected  <= 1'b0;
            ref_is_10M    <= 1'b0;
            ref_is_pps    <= 1'b0;
            fast_edge_cnt <= 17'd0;
            fast_win_cnt  <= 22'd0;
        end else if (ref_rising) begin
            refcnt       <= 28'd1;
            ref_detected <= 1'b1;
            ref_is_pps   <= ((refcnt >= REF_PERIOD_PPS_MIN) && (refcnt <= REF_PERIOD_PPS_MAX));

            if ((refcnt >= REF_PERIOD_10MHZ_EDGE_MIN) && (refcnt <= REF_PERIOD_10MHZ_EDGE_MAX)) begin
                if (fast_edge_cnt == REF_10MHZ_WIN_EDGES) begin
                    ref_is_10M    <= ((fast_win_cnt >= REF_10MHZ_WIN_TICKS_MIN) &&
                                      (fast_win_cnt <= REF_10MHZ_WIN_TICKS_MAX));
                    fast_edge_cnt <= 17'd1;
                    fast_win_cnt  <= 22'd1;
                end else begin
                    fast_edge_cnt <= fast_edge_cnt + 17'd1;
                    fast_win_cnt  <= (fast_edge_cnt == 17'd0) ? 22'd1 : (fast_win_cnt + 22'd1);
                end
            end else begin
                ref_is_10M    <= 1'b0;
                fast_edge_cnt <= 17'd0;
                fast_win_cnt  <= 22'd0;
            end
        end else if ((ref_is_10M && (refcnt > REF_PERIOD_10MHZ_TIMEOUT)) ||
                     (refcnt > REF_PERIOD_PPS_MAX)) begin
            // Reference lost
            refcnt        <= 28'd0;
            ref_detected  <= 1'b0;
            ref_is_10M    <= 1'b0;
            ref_is_pps    <= 1'b0;
            fast_edge_cnt <= 17'd0;
            fast_win_cnt  <= 22'd0;
        end else if (ref_detected) begin
            refcnt <= refcnt + 28'd1;
            if (fast_edge_cnt != 17'd0) begin
                if (fast_win_cnt <= REF_10MHZ_WIN_TICKS_MAX)
                    fast_win_cnt <= fast_win_cnt + 22'd1;
                else begin
                    ref_is_10M    <= 1'b0;
                    fast_edge_cnt <= 17'd0;
                    fast_win_cnt  <= 22'd0;
                end
            end
        end
    end

    always @(*) begin
        nxt_lcnt = recycle ? 28'd0 : (lcnt + 28'd1);
        if (ref_is_pps && ref_rising)
            nxt_lcnt = 28'd0;
    end

    // R divider
    wire [23:0] rdiv = ref_is_10M ? RDIV_10MHZ : RDIV_PPS;
    reg  [23:0] rcnt;
    wire [23:0] next_rcnt = ~valid_ref ? 24'd0 : (rcnt == rdiv) ? 24'd1 : (rcnt + 24'd1);
    reg         r_rising;
    always @(posedge clk) begin
        if (reset) begin
            rcnt     <= 24'd0;
            r_rising <= 1'b0;
        end else begin
            if (ref_rising)
                rcnt <= next_rcnt;
            r_rising <= (ref_rising && ((ref_is_10M && (rcnt == rdiv)) || ref_is_pps));
        end
    end

    // N divider
    wire [25:0] ndiv = ref_is_10M ? NDIV_10MHZ : NDIV_PPS;
    reg  [25:0] ncnt;
    wire [25:0] next_ncnt = ~valid_ref ? 26'd0 : (ncnt == ndiv) ? 26'd1 : (ncnt + 26'd1);
    reg         n_rising;
    always @(posedge clk) begin
        if (reset) begin
            ncnt     <= 26'd0;
            n_rising <= 1'b0;
        end else begin
            if (refclk_rising)
                ncnt <= next_ncnt;
            n_rising <= (refclk_rising && (ncnt == ndiv));
        end
    end

    // Frequency Counter
    wire signed [28:0] period = ref_is_10M ? PFD_PERIOD_10MHZ : PFD_PERIOD_PPS;
    reg  signed [28:0] r_period_cnt;
    reg  signed [28:0] freq_err;
    always @(posedge clk) begin
        if (reset | ~valid_ref) begin
            r_period_cnt <= 29'sd0;
            freq_err     <= 29'sd0;
        end else if (r_rising) begin
            r_period_cnt <= 29'sd1;
            freq_err     <= period - r_period_cnt;
        end else begin
            r_period_cnt <= r_period_cnt + 29'sd1;
        end
    end

    // Phase Counter
    reg signed [28:0] lead_cnt;
    reg               lead_cnt_ena;
    reg signed [28:0] lead;

    always @(posedge clk) begin
        if (reset) begin
            lead_cnt     <= 29'sd0;
            lead_cnt_ena <= 1'b0;
            lead         <= 29'sd0;
        end else if (~valid_ref | n_rising) begin
            lead_cnt     <= 29'sd0;
            lead_cnt_ena <= 1'b1;
            if (r_rising)
                lead <= 29'sd0;
        end else if (r_rising) begin
            if (lead_cnt_ena)
                lead <= lead_cnt - 29'sd1;
            else
                lead <= 29'sd1;
            lead_cnt_ena <= 1'b0;
        end else if (lead_cnt_ena) begin
            lead_cnt <= lead_cnt - 29'sd1;
        end
    end

    // PFD State Machine
    localparam [9:0] MEASURE                = 10'b00_0000_0001;
    localparam [9:0] CAPTURE                = 10'b00_0000_0010;
    localparam [9:0] CAPTURE_LAG            = 10'b00_0000_0100;
    localparam [9:0] CAPTURE_LEAD           = 10'b00_0000_1000;
    localparam [9:0] CALCULATE_ERROR        = 10'b00_0001_0000;
    localparam [9:0] CALCULATE_10M_GAIN     = 10'b00_0010_0000;
    localparam [9:0] CALCULATE_PPS_GAIN     = 10'b00_0100_0000;
    localparam [9:0] CALCULATE_ADJUSTMENT   = 10'b00_1000_0000;
    localparam [9:0] CALCULATE_OUTPUT_VALUE = 10'b01_0000_0000;
    localparam [9:0] APPLY_OUTPUT_VALUE     = 10'b10_0000_0000;

    reg [9:0]          state;
    reg [15:0]         daco = 16'd32767;
    wire signed [28:0] lock_margin = ref_is_10M ? LOCK_MARGIN_10MHZ : LOCK_MARGIN_PPS;
    wire signed [28:0] lag         = lead + period;
    reg  signed [28:0] phase_err;
    reg  signed [28:0] err;
    reg  signed [28:0] shift;
    reg  signed [28:0] adj;
    reg  signed [28:0] adj_buff;
    wire signed [28:0] dacv = {13'd0, daco};
    reg  signed [28:0] sum;
    reg  [2:0]         ld;

    always @(posedge clk) begin
        if (reset || ~valid_ref) begin
            state     <= MEASURE;
            daco      <= 16'd32767;
            phase_err <= 29'sd0;
            err       <= 29'sd0;
            shift     <= 29'sd0;
            adj       <= 29'sd0;
            adj_buff  <= 29'sd0;
            sum       <= 29'sd0;
            ld        <= 3'd0;
        end else begin
            case (state)
                MEASURE: begin
                    if (r_rising)
                        state <= CAPTURE;
                end
                CAPTURE: begin
                    if (lag < -lead)
                        state <= CAPTURE_LAG;
                    else
                        state <= CAPTURE_LEAD;
                end
                CAPTURE_LAG: begin
                    phase_err <= lag;
                    ld        <= {ld[1:0], (lag <= lock_margin)};
                    state     <= CALCULATE_ERROR;
                end
                CAPTURE_LEAD: begin
                    phase_err <= lead;
                    ld        <= {ld[1:0], (-lead <= lock_margin)};
                    state     <= CALCULATE_ERROR;
                end
                CALCULATE_ERROR: begin
                    err   <= phase_err + freq_err;
                    state <= ref_is_10M ? CALCULATE_10M_GAIN : CALCULATE_PPS_GAIN;
                end
                CALCULATE_10M_GAIN: begin
                    shift <= (err < -7 || err > 7) ? 29'sd7 : (err < 0 ? -err : err);
                    state <= CALCULATE_ADJUSTMENT;
                end
                CALCULATE_PPS_GAIN: begin
                    // Computed one cycle after CALCULATE_ERROR so err holds the current cycle's error
                    adj_buff <= (err <<< 4);
                    state    <= CALCULATE_ADJUSTMENT;
                end
                CALCULATE_ADJUSTMENT: begin
                    if (ref_is_10M) begin
                        case (shift)
                            29'sd0:  adj <= err;
                            29'sd1:  adj <= err <<< 1;
                            29'sd2:  adj <= err <<< 2;
                            29'sd3:  adj <= err <<< 3;
                            29'sd4:  adj <= err <<< 4;
                            29'sd5:  adj <= err <<< 5;
                            29'sd6:  adj <= err <<< 6;
                            29'sd7:  adj <= err <<< 7;
                            default: adj <= err <<< 7;
                        endcase
                    end else begin
                        adj <= adj_buff - err; // 15 * err[n]
                    end
                    state <= CALCULATE_OUTPUT_VALUE;
                end
                CALCULATE_OUTPUT_VALUE: begin
                    sum   <= dacv + adj;
                    state <= APPLY_OUTPUT_VALUE;
                end
                APPLY_OUTPUT_VALUE: begin
                    if (sum < 29'sd0)
                        daco <= 16'd0;
                    else if (sum > 29'sd65535)
                        daco <= 16'd65535;
                    else
                        daco <= sum[15:0];
                    state <= MEASURE;
                end
                default: begin
                    state <= MEASURE;
                end
            endcase
        end
    end

    always @(posedge clk) begin
        if (reset)
            locked <= 1'b0;
        else
            locked <= (ld == 3'b111);
    end

    DACx311_auto_spi #(.DAC_BITS(8)) dac (
        .clk    (clk),
        .reset  (reset),
        .dat    (daco),
        .sclk   (sclk),
        .mosi   (mosi),
        .sync_n (sync_n)
    );
endmodule
