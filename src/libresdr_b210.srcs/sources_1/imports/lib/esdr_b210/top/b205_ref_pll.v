//
// Copyright 2015 Ettus Research, a National Instruments Company
//
// SPDX-License-Identifier: LGPL-3.0-or-later
//
// VCTCXO disciplining loop adapted for LibreSDR B220 Mini's 8-bit DAC5311.
//
// Because 1 LSB of an 8-bit VCTCXO DAC is ~0.08-0.12 ppm (~200-580 Hz RF LO
// step at 2.4-5.8 GHz), a phase-integrating 16-bit loop limit-cycles +/-1 LSB
// continuously when zero error sits between two DAC codes. This controller
// instead implements a two-stage 8-bit frequency-locked loop (FLL) with an
// explicit deadband and hysteresis:
//   1. Fast acquisition: 10 Hz coarse updates in 10 MHz mode (K = 1/4 LSB/tick)
//      handing off to 1 Hz (10-interval telescoping sum, 0.005 ppm/tick) fine
//      convergence (K = 1/32 LSB/tick, shared with 1 PPS mode).
//   2. Quiet hold: once 1-second frequency error is within DEADBAND_ENTER
//      (+/-14 ticks = +/-0.070 ppm, ~+/-0.6 LSB), dac_code freezes cleanly ->
//      zero SPI traffic and zero mid-frame LO jumps under steady temperature.
//   3. Thermal drift tracking: while parked, persistent drift exceeding
//      DEADBAND_EXIT (+/-18 ticks = +/-0.090 ppm) for HOLD_DRIFT_CONFIRM
//      consecutive 1-second windows applies a single +/-1 LSB step and stays
//      parked; large disturbances (> REACQ_THRESH) trigger fast re-acquisition.
//

module b205_ref_pll #(
    parameter integer SIM_SCALE = 1
)(
    input  wire reset,
    input  wire clk,      // 200 MHz sample clock (5x VCTCXO from gen_clks)
    input  wire refclk,   // 40 MHz reference clock (retained for port compatibility)
    input  wire ref,      // PPS or 10 MHz external reference
    output reg  lpps,
    output wire is10meg,
    output reg  locked,

    // SPI lines to VCTCXO DAC (DAC5311)
    output wire sclk,
    output wire mosi,
    output wire sync_n
    );

    // Base parameters
    localparam integer SAMPLE_CLOCK_FREQ = 200_000_000;
    localparam integer REF_FREQ_PPS      = 1;
    localparam integer REF_FREQ_10MHZ    = 10_000_000;
    localparam integer PFD_FREQ_PPS      = 1;
    localparam integer PFD_FREQ_10MHZ    = 10;

    // Lock detection parameters (+/-1 ppm)
    localparam integer LOCK_TOLERANCE_PPM = 1;
    localparam signed [28:0] LOCK_MARGIN_PPS   = (SAMPLE_CLOCK_FREQ / 1_000_000) * LOCK_TOLERANCE_PPM / PFD_FREQ_PPS;   // 200 ticks
    localparam signed [28:0] LOCK_MARGIN_10MHZ = (SAMPLE_CLOCK_FREQ / 1_000_000) * LOCK_TOLERANCE_PPM / PFD_FREQ_10MHZ; // 20 ticks

    // Reference frequency detection parameters
    // 1 PPS: +/-50 ppm over 200,000,000 sample ticks (tolerates wide-pull VCTCXO startup offset).
    // 10 MHz: single-cycle sanity check (18..22 ticks) combined with a 100,000-edge
    //         (10 ms = 2,000,000 ticks) validator accepting +/-50 ppm so unlocked
    //         VCTCXO drift is tolerated while non-10 MHz clocks/noise are rejected.
    localparam [27:0] REF_PERIOD_PPS            = (SAMPLE_CLOCK_FREQ / REF_FREQ_PPS) / SIM_SCALE;
    localparam [27:0] REF_PERIOD_PPS_TOL        = ((SAMPLE_CLOCK_FREQ / 1_000_000) * 50 / REF_FREQ_PPS) + 1;
    localparam [27:0] REF_PERIOD_PPS_MIN        = REF_PERIOD_PPS - REF_PERIOD_PPS_TOL;
    localparam [27:0] REF_PERIOD_PPS_MAX        = REF_PERIOD_PPS + REF_PERIOD_PPS_TOL;
    localparam [27:0] REF_PERIOD_10MHZ_EDGE_MIN = 28'd18;
    localparam [27:0] REF_PERIOD_10MHZ_EDGE_MAX = 28'd22;
    localparam [27:0] REF_PERIOD_10MHZ_TIMEOUT  = 28'd30;
    localparam [16:0] REF_10MHZ_WIN_EDGES       = 100_000 / SIM_SCALE;
    localparam [21:0] REF_10MHZ_WIN_NOM         = REF_10MHZ_WIN_EDGES * 20;
    localparam [21:0] REF_10MHZ_WIN_TICKS_MIN   = REF_10MHZ_WIN_NOM - 22'd100; // -50 ppm
    localparam [21:0] REF_10MHZ_WIN_TICKS_MAX   = REF_10MHZ_WIN_NOM + 22'd100; // +50 ppm

    // Local PPS generator bounds (1 Hz, ~25% duty cycle)
    localparam [27:0] LPPS_MAX    = REF_PERIOD_PPS - 28'd1;
    localparam [27:0] LPPS_THRESH = (REF_PERIOD_PPS / 28'd4) * 28'd3;

    // R divider parameters
    localparam [23:0] RDIV_PPS   = REF_FREQ_PPS / PFD_FREQ_PPS;
    localparam [23:0] RDIV_10MHZ = (REF_FREQ_10MHZ / PFD_FREQ_10MHZ) / SIM_SCALE;

    // PFD measurement periods (in 200 MHz clk ticks)
    localparam signed [28:0] PFD_PERIOD_PPS   = (SAMPLE_CLOCK_FREQ / PFD_FREQ_PPS) / SIM_SCALE;
    localparam signed [28:0] PFD_PERIOD_10MHZ = (SAMPLE_CLOCK_FREQ / PFD_FREQ_10MHZ) / SIM_SCALE;

    // 8-bit DAC5311 FLL & deadband/hysteresis parameters
    // 1-second measurement resolution: 1 tick = 0.005 ppm (both 1 PPS and 10-interval 10 MHz sum).
    // 8-bit DAC step on +/-10..15 ppm VCTCXO: ~0.078..0.117 ppm/LSB (~15.6..23.4 ticks/LSB).
    localparam [7:0]         DAC_INIT_CODE      = 8'h80;   // Exact mid-scale (16'h8000)
    localparam [3:0]         FINE_WIN_10MHZ     = 4'd10;   // 10 x 0.1 s = 1.0 s telescoping window
    localparam signed [28:0] COARSE_HANDOFF_10M = 29'sd2;  // +/-0.10 ppm @ 10 Hz -> switch to 1 s fine
    localparam signed [28:0] COARSE_REENTRY_10M = 29'sd8;  // +/-0.40 ppm @ 10 Hz -> fast coarse reentry
    localparam signed [28:0] DEADBAND_ENTER     = 29'sd14; // +/-0.070 ppm (~+/-0.6 LSB @ +/-15 ppm)
    localparam signed [28:0] DEADBAND_EXIT      = 29'sd18; // +/-0.090 ppm (+0.020 ppm hysteresis)
    localparam signed [28:0] REACQ_THRESH       = 29'sd36; // +/-0.180 ppm -> exit hold to re-acquire
    localparam [1:0]         HOLD_DRIFT_CONFIRM = 2'd2;    // Consecutive 1 s windows before +/-1 LSB step

    // Local PPS generator (1 Hz, ~25% duty cycle) aligned to external 1 PPS when locked to PPS
    reg [27:0] lcnt, nxt_lcnt;
    wire recycle = (lcnt == LPPS_MAX);

    always @(posedge clk) begin
        if (reset) begin
            lcnt <= 28'd0;
            lpps <= 1'b0;
        end else begin
            lcnt <= nxt_lcnt;
            lpps <= (lcnt > LPPS_THRESH);
        end
    end

    // Synchronize external reference into 200 MHz sample clock domain
    (* ASYNC_REG = "TRUE" *) reg [3:0] refsmp;
    always @(posedge clk) begin
        if (reset)
            refsmp <= 4'b0;
        else
            refsmp <= {refsmp[2:0], ref};
    end

    // Rising edge detection
    wire ref_rising = (refsmp[3:2] == 2'b01);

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

    // R divider: pre-loaded to 1 while ~valid_ref so the very first 10 MHz PFD
    // interval spans exactly RDIV_10MHZ reference edges (no 1-edge startup bias).
    wire [23:0] rdiv = ref_is_10M ? RDIV_10MHZ : RDIV_PPS;
    reg  [23:0] rcnt;
    reg         r_rising;
    always @(posedge clk) begin
        if (reset || ~valid_ref) begin
            rcnt     <= 24'd1;
            r_rising <= 1'b0;
        end else begin
            if (ref_rising)
                rcnt <= (rcnt == rdiv) ? 24'd1 : (rcnt + 24'd1);
            r_rising <= (ref_rising && ((ref_is_10M && (rcnt == rdiv)) || ref_is_pps));
        end
    end

    // Frequency Counter (positive freq_err => VCTCXO too slow => increase DAC code)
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

    // Operating modes for 8-bit FLL controller
    localparam [1:0] MODE_ACQ_COARSE = 2'd0; // 10 MHz fast 10 Hz acquisition
    localparam [1:0] MODE_ACQ_FINE   = 2'd1; // 1.0 s fine convergence (10 MHz & 1 PPS)
    localparam [1:0] MODE_HOLD       = 2'd2; // Parked in deadband (zero SPI chatter)

    // Pipelined per-update FSM (shallow logic per stage for 200 MHz timing closure)
    localparam [6:0] ST_IDLE           = 7'b000_0001;
    localparam [6:0] ST_ABS_FREQ       = 7'b000_0010;
    localparam [6:0] ST_LOCK_AND_ROUTE = 7'b000_0100;
    localparam [6:0] ST_ABS_EVAL       = 7'b000_1000;
    localparam [6:0] ST_CALC_COARSE    = 7'b001_0000;
    localparam [6:0] ST_CALC_FINE      = 7'b010_0000;
    localparam [6:0] ST_APPLY_DAC      = 7'b100_0000;

    reg [6:0]          state;
    reg [1:0]          loop_mode;
    reg [7:0]          dac_code = DAC_INIT_CODE;
    wire [15:0]        daco     = {dac_code, 8'h00};
    wire signed [28:0] lock_margin = ref_is_10M ? LOCK_MARGIN_10MHZ : LOCK_MARGIN_PPS;

    reg                freq_neg;
    reg  signed [28:0] abs_freq_err;
    reg  [3:0]         win_cnt;
    reg  signed [28:0] win_sum;
    reg  signed [28:0] eval_err;
    reg                eval_neg;
    reg  signed [28:0] abs_eval_err;
    reg  [1:0]         drift_cnt;
    reg                drift_sign;
    reg  signed [9:0]  dac_step;
    reg  [2:0]         ld;

    // Rounded proportional step magnitudes clamped to [1, 255] DAC codes:
    //   Coarse (10 Hz, 0.05 ppm/tick):  K = 1/4  LSB/tick (monotonic for <= +/-20 ppm VCTCXO)
    //   Fine   (1 Hz,  0.005 ppm/tick): K = 1/32 LSB/tick (monotonic for <= +/-15 ppm VCTCXO)
    // Equivalent to ((abs_eval_err + 2) >>> 2) and ((abs_eval_err + 16) >>> 5)
    // clamped to [1, 255], factored into an 8-bit rounded slice plus bit-level
    // saturation detect so 200 MHz timing closes with wide margin.
    wire        coarse_sat      = (|abs_eval_err[27:10]) ||
                                  ((&abs_eval_err[9:3]) && (abs_eval_err[2] | abs_eval_err[1]));
    wire [7:0]  coarse_rnd      = abs_eval_err[9:2] + {7'd0, abs_eval_err[1]};
    wire signed [9:0] coarse_step_mag = abs_eval_err[28]        ? 10'sd1   :
                                        coarse_sat              ? 10'sd255 :
                                        (coarse_rnd <= 8'd1)    ? 10'sd1   :
                                                                  {2'b00, coarse_rnd};

    wire        fine_sat        = (|abs_eval_err[27:13]) ||
                                  ((&abs_eval_err[12:6]) && (abs_eval_err[5] | abs_eval_err[4]));
    wire [7:0]  fine_rnd        = abs_eval_err[12:5] + {7'd0, abs_eval_err[4]};
    wire signed [9:0] fine_step_mag   = abs_eval_err[28]        ? 10'sd1   :
                                        fine_sat                ? 10'sd255 :
                                        (fine_rnd <= 8'd1)      ? 10'sd1   :
                                                                  {2'b00, fine_rnd};

    wire signed [10:0] dac_code_s = {3'b000, dac_code};
    wire signed [10:0] dac_step_s = {dac_step[9], dac_step};
    wire signed [10:0] next_dac   = dac_code_s + dac_step_s;

    always @(posedge clk) begin
        if (reset || ~valid_ref) begin
            state        <= ST_IDLE;
            loop_mode    <= MODE_ACQ_COARSE;
            dac_code     <= DAC_INIT_CODE;
            freq_neg     <= 1'b0;
            abs_freq_err <= 29'sd0;
            win_cnt      <= 4'd0;
            win_sum      <= 29'sd0;
            eval_err     <= 29'sd0;
            eval_neg     <= 1'b0;
            abs_eval_err <= 29'sd0;
            drift_cnt    <= 2'd0;
            drift_sign   <= 1'b0;
            dac_step     <= 10'sd0;
            ld           <= 3'd0;
        end else begin
            case (state)
                ST_IDLE: begin
                    if (r_rising)
                        state <= ST_ABS_FREQ;
                end

                ST_ABS_FREQ: begin
                    freq_neg     <= freq_err[28];
                    abs_freq_err <= freq_err[28] ? -freq_err : freq_err;
                    state        <= ST_LOCK_AND_ROUTE;
                end

                ST_LOCK_AND_ROUTE: begin
                    ld <= {ld[1:0], (abs_freq_err <= lock_margin)};

                    if (ref_is_10M) begin
                        if (loop_mode == MODE_ACQ_COARSE) begin
                            if (abs_freq_err <= COARSE_HANDOFF_10M) begin
                                // Within ~1 LSB at 10 Hz: start a clean 1.0 s fine measurement
                                loop_mode <= MODE_ACQ_FINE;
                                win_cnt   <= 4'd0;
                                win_sum   <= 29'sd0;
                                drift_cnt <= 2'd0;
                                state     <= ST_IDLE;
                            end else begin
                                eval_neg     <= freq_neg;
                                abs_eval_err <= abs_freq_err;
                                state        <= ST_CALC_COARSE;
                            end
                        end else if (abs_freq_err > COARSE_REENTRY_10M) begin
                            // Large disturbance during fine/hold: immediately re-acquire at 10 Hz
                            loop_mode    <= MODE_ACQ_COARSE;
                            win_cnt      <= 4'd0;
                            win_sum      <= 29'sd0;
                            drift_cnt    <= 2'd0;
                            eval_neg     <= freq_neg;
                            abs_eval_err <= abs_freq_err;
                            state        <= ST_CALC_COARSE;
                        end else if (win_cnt == (FINE_WIN_10MHZ - 4'd1)) begin
                            // Telescoping 10-interval (1.0 s) frequency error: 0.005 ppm/tick
                            eval_err <= win_sum + freq_err;
                            win_cnt  <= 4'd0;
                            win_sum  <= 29'sd0;
                            state    <= ST_ABS_EVAL;
                        end else begin
                            win_sum <= win_sum + freq_err;
                            win_cnt <= win_cnt + 4'd1;
                            state   <= ST_IDLE;
                        end
                    end else begin
                        // 1 PPS mode: freq_err is already a 1.0 s (0.005 ppm/tick) measurement
                        if (loop_mode == MODE_ACQ_COARSE)
                            loop_mode <= MODE_ACQ_FINE;
                        eval_neg     <= freq_neg;
                        abs_eval_err <= abs_freq_err;
                        state        <= ST_CALC_FINE;
                    end
                end

                ST_ABS_EVAL: begin
                    eval_neg     <= eval_err[28];
                    abs_eval_err <= eval_err[28] ? -eval_err : eval_err;
                    state        <= ST_CALC_FINE;
                end

                ST_CALC_COARSE: begin
                    dac_step <= eval_neg ? -coarse_step_mag : coarse_step_mag;
                    state    <= ST_APPLY_DAC;
                end

                ST_CALC_FINE: begin
                    if (loop_mode != MODE_HOLD) begin
                        if (abs_eval_err <= DEADBAND_ENTER) begin
                            // Parked inside 8-bit quantization deadband: freeze DAC
                            loop_mode <= MODE_HOLD;
                            drift_cnt <= 2'd0;
                            dac_step  <= 10'sd0;
                            state     <= ST_IDLE;
                        end else begin
                            dac_step <= eval_neg ? -fine_step_mag : fine_step_mag;
                            state    <= ST_APPLY_DAC;
                        end
                    end else begin
                        // Quiet HOLD state
                        if (abs_eval_err <= DEADBAND_EXIT) begin
                            drift_cnt <= 2'd0;
                            dac_step  <= 10'sd0;
                            state     <= ST_IDLE;
                        end else if (abs_eval_err > REACQ_THRESH) begin
                            // Large frequency shock: leave hold and re-acquire
                            loop_mode <= MODE_ACQ_FINE;
                            drift_cnt <= 2'd0;
                            dac_step  <= eval_neg ? -fine_step_mag : fine_step_mag;
                            state     <= ST_APPLY_DAC;
                        end else if ((drift_cnt == (HOLD_DRIFT_CONFIRM - 2'd1)) &&
                                     (eval_neg == drift_sign)) begin
                            // Confirmed thermal/aging drift: single clean +/-1 LSB step, stay parked
                            drift_cnt <= 2'd0;
                            dac_step  <= eval_neg ? -10'sd1 : 10'sd1;
                            state     <= ST_APPLY_DAC;
                        end else begin
                            if ((drift_cnt != 2'd0) && (eval_neg == drift_sign)) begin
                                drift_cnt <= drift_cnt + 2'd1;
                            end else begin
                                drift_cnt  <= 2'd1;
                                drift_sign <= eval_neg;
                            end
                            dac_step <= 10'sd0;
                            state    <= ST_IDLE;
                        end
                    end
                end

                ST_APPLY_DAC: begin
                    if (next_dac < 11'sd0)
                        dac_code <= 8'd0;
                    else if (next_dac > 11'sd255)
                        dac_code <= 8'd255;
                    else
                        dac_code <= next_dac[7:0];
                    state <= ST_IDLE;
                end

                default: begin
                    state <= ST_IDLE;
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
