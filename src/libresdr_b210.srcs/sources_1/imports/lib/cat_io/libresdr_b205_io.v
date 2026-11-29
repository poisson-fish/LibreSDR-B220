//
// Copyright 2015 Ettus Research, A National Instruments Company
// SPDX-License-Identifier: LGPL-3.0-or-later
//
// Description: LibreSDR B220 Mini AD9361 CMOS DDR I/O interface
//
// Clocking & MIMO architecture:
// - rx_clk (CAT_DCLK_P, Bank 15 P-side SRCC pin J20) drives a matched global
//   BUFG (cat_clk, 1x CAT_DCLK_P) and global BUFGCE (radio_clk: 1x in SISO,
//   /2 in MIMO) in parallel via dedicated 7-series clock routing.
// - Because BUFG and BUFGCE share the same SRCC input and global clock column,
//   cat_clk and radio_clk are phase-aligned with near-zero skew, eliminating
//   BUFR-to-BUFG skew and enabling full Vivado STA with no false-path hack.
// - MIMO RX double-buffers CH1 and commits (RX0, RX1) atomically on the same
//   cat_clk edge, eliminating the 50/50 1-sample inter-channel phase skew.
// - In MIMO mode, radio_clk_ce phase-locks to falling edges of rx_frame_r
//   (when RX0/RX1 commit) so radio_clk always rises 1 full cat_clk cycle later
//   (deterministic Phase A), while toggling freely at /2 if rx_frame is static
//   so radio_clk can never stall during AD9361 ALERT/SPI configuration.
// - MIMO TX captures radio_clk samples 1 full cat_clk cycle after each
//   radio_clk rising edge (deterministic phase lock to radio_clk_ce).
// - SISO TX selects radio 0 vs. radio 1 using cycle-exact hardware TX-active
//   strobes (tx0_active / tx1_active), falling back to non-zero idle data
//   ({tx_i1, tx_q1} != 0) when both radios are idle so SR_CODEC_IDLE works on
//   either radio without dropping zero samples during active bursts.
//

module libresdr_b205_io (
  input areset,
  input mimo,
  input tx0_active,
  input tx1_active,
  // Baseband sample interface
  output radio_clk,
  output reg [11:0] rx_i0,
  output reg [11:0] rx_q0,
  output reg [11:0] rx_i1,
  output reg [11:0] rx_q1,
  output reg rx_stb,
  input [11:0] tx_i0,
  input [11:0] tx_q0,
  input [11:0] tx_i1,
  input [11:0] tx_q1,
  output reg tx_stb,
  // AD9361 interface
  input rx_clk,
  input rx_frame,
  input [11:0] rx_data,
  output tx_clk,
  output tx_frame,
  output [11:0] tx_data
);

  /****************************************************************************
  ** Clocking: Parallel BUFG (cat_clk) + BUFGCE (radio_clk) from SRCC rx_clk
  ****************************************************************************/
  wire cat_clk;
  reg  radio_clk_ce = 1'b1;

  BUFG bufg_cat_clk (
    .I (rx_clk),
    .O (cat_clk)
  );

  BUFGCE #(
    .SIM_DEVICE("7SERIES")
  ) bufgce_radio_clk (
    .I  (rx_clk),
    .CE (radio_clk_ce),
    .O  (radio_clk)
  );

  // Async-assert, sync-deassert capture of areset into cat_clk.
  // Asserts asynchronously so a UHD codec_arst pulse (during which AD9361
  // stops CAT_DCLK_P) still latches reset and holds cat_rst_async[2] HIGH
  // for 3 cat_clk cycles once CAT_DCLK_P resumes.
  (* ASYNC_REG = "TRUE" *) reg [2:0] cat_rst_async = 3'b111;
  always @(posedge cat_clk or posedge areset) begin
    if (areset)
      cat_rst_async <= 3'b111;
    else
      cat_rst_async <= {cat_rst_async[1:0], 1'b0};
  end

  // Re-synchronize cat_rst_async[2] into cat_clk so both assertion and
  // deassertion of cat_rst are synchronous to posedge cat_clk (preventing
  // metastability on radio_clk_ce / BUFGCE if areset asserts while
  // CAT_DCLK_P is still toggling).
  wire cat_rst;
  synchronizer #(.STAGES(2), .INITIAL_VAL(1'b1)) synchronizer_cat_rst (
    .clk(cat_clk), .rst(1'b0), .in(cat_rst_async[2]), .out(cat_rst)
  );

  // Synchronize MIMO control into the always-running cat_clk domain
  wire mimo_sync;
  synchronizer synchronizer_mimo (
    .clk(cat_clk), .rst(cat_rst), .in(mimo), .out(mimo_sync)
  );

  /****************************************************************************
  ** RX Capture Interface
  ****************************************************************************/
  wire [11:0] rx_i, rx_q;
  genvar n;
  generate
    for (n = 0; n < 12; n = n + 1) begin : gen_rx_iddr
      IDDR #(.DDR_CLK_EDGE("SAME_EDGE")) iddr (
        .C(cat_clk), .CE(1'b1), .R(1'b0), .S(1'b0),
        .D(rx_data[n]), .Q1(rx_q[n]), .Q2(rx_i[n])
      );
    end
  endgenerate

  wire rx_frame_rising, rx_frame_falling;
  IDDR #(.DDR_CLK_EDGE("SAME_EDGE")) iddr_frame (
    .C(cat_clk), .CE(1'b1), .R(1'b0), .S(1'b0),
    .D(rx_frame), .Q1(rx_frame_rising), .Q2(rx_frame_falling)
  );

  // Pipeline IDDR outputs into cat_clk domain
  reg [11:0] rx_i_r, rx_q_r;
  reg        rx_frame_r    = 1'b0;
  reg        rx_frame_prev = 1'b0;
  always @(posedge cat_clk) begin
    rx_i_r        <= rx_i;
    rx_q_r        <= rx_q;
    rx_frame_r    <= rx_frame_rising;
    rx_frame_prev <= rx_frame_r;
  end

  // Generate glitch-free /2 clock enable in MIMO mode; always enabled in SISO/reset.
  // Phase-lock to genuine falling transitions of rx_frame_r (the exact cat_clk edge
  // on which rx_i0/rx_q0/rx_i1/rx_q1 commit) so radio_clk_ce becomes 1 AFTER that
  // edge and radio_clk rises one full cat_clk cycle later (Phase A):
  //   - Already in Phase A (radio_clk_ce == 0): identical to ~radio_clk_ce.
  //   - Misaligned Phase B (radio_clk_ce == 1): holds 1 once to slip cleanly into Phase A.
  //   - Static rx_frame (0 or 1, e.g. AD9361 in ALERT): toggles freely at /2 (stall-safe).
  always @(posedge cat_clk) begin
    if (cat_rst) begin
      radio_clk_ce <= 1'b1;
    end else if (mimo_sync) begin
      if (rx_frame_prev && !rx_frame_r) begin
        radio_clk_ce <= 1'b1;
      end else begin
        radio_clk_ce <= ~radio_clk_ce;
      end
    end else begin
      radio_clk_ce <= 1'b1;
    end
  end

  // Double-buffer CH1 in MIMO mode so RX0 and RX1 commit coherently on the same edge
  reg [11:0] rx_i1_stage, rx_q1_stage;
  always @(posedge cat_clk) begin
    if (cat_rst) begin
      rx_i1_stage <= 12'd0;
      rx_q1_stage <= 12'd0;
      rx_i0       <= 12'd0;
      rx_q0       <= 12'd0;
      rx_i1       <= 12'd0;
      rx_q1       <= 12'd0;
      rx_stb      <= 1'b0;
    end else if (mimo_sync) begin
      if (rx_frame_r) begin
        rx_i1_stage <= rx_i_r;
        rx_q1_stage <= rx_q_r;
        rx_stb      <= 1'b0;
      end else begin
        rx_i0       <= rx_i_r;
        rx_q0       <= rx_q_r;
        rx_i1       <= rx_i1_stage;
        rx_q1       <= rx_q1_stage;
        rx_stb      <= 1'b1;
      end
    end else begin
      rx_i0       <= rx_i_r;
      rx_q0       <= rx_q_r;
      rx_i1       <= rx_i_r;
      rx_q1       <= rx_q_r;
      rx_stb      <= 1'b1;
    end
  end

  /****************************************************************************
  ** TX Output Interface
  ****************************************************************************/
  reg [11:0] tx_i, tx_q;
  reg        tx_frame_int = 1'b1;

  generate
    for (n = 0; n < 12; n = n + 1) begin : gen_tx_oddr
      ODDR #(.DDR_CLK_EDGE("SAME_EDGE")) oddr (
        .C(cat_clk), .CE(1'b1), .R(1'b0), .S(1'b0),
        .D1(tx_i[n]), .D2(tx_q[n]), .Q(tx_data[n])
      );
    end
  endgenerate

  ODDR #(.DDR_CLK_EDGE("SAME_EDGE")) oddr_frame (
    .C(cat_clk), .CE(1'b1), .R(1'b0), .S(1'b0),
    // In SISO mode, TX frame is asserted only on the rising edge (I slot)
    .D1(tx_frame_int), .D2(tx_frame_int & mimo_sync), .Q(tx_frame)
  );

  ODDR #(.DDR_CLK_EDGE("SAME_EDGE")) oddr_clk (
    .C(cat_clk), .CE(1'b1), .R(1'b0), .S(1'b0),
    .D1(1'b1), .D2(1'b0), .Q(tx_clk)
  );

  // In MIMO mode, radio_clk rises on edges where pre-edge radio_clk_ce == 1.
  // Sample b200_core's TX outputs one full cat_clk cycle later (radio_clk_ce == 0)
  // so launch-to-capture alignment is deterministic across every boot/rate change.
  reg [11:0] tx_i0_hold, tx_q0_hold;
  always @(posedge cat_clk) begin
    if (cat_rst) begin
      tx_stb       <= 1'b0;
      tx_frame_int <= 1'b1;
      tx_i         <= 12'd0;
      tx_q         <= 12'd0;
      tx_i0_hold   <= 12'd0;
      tx_q0_hold   <= 12'd0;
    end else if (mimo_sync) begin
      if (~radio_clk_ce) begin
        tx_stb       <= 1'b1;
        tx_frame_int <= 1'b1;
        tx_i         <= tx_i1;
        tx_q         <= tx_q1;
        tx_i0_hold   <= tx_i0;
        tx_q0_hold   <= tx_q0;
      end else begin
        tx_stb       <= 1'b0;
        tx_frame_int <= 1'b0;
        tx_i         <= tx_i0_hold;
        tx_q         <= tx_q0_hold;
      end
    end else begin
      tx_stb       <= 1'b1;
      tx_frame_int <= 1'b1;
      if (tx0_active) begin
        tx_i <= tx_i0;
        tx_q <= tx_q0;
      end else if (tx1_active) begin
        tx_i <= tx_i1;
        tx_q <= tx_q1;
      end else if ({tx_i1, tx_q1} != 24'd0) begin
        // Both radios idle (e.g. SR_CODEC_IDLE / codec_loopback_self_test):
        // propagate non-zero idle words from radio_1 (default B210 Port 1).
        tx_i <= tx_i1;
        tx_q <= tx_q1;
      end else begin
        tx_i <= tx_i0;
        tx_q <= tx_q0;
      end
    end
  end

endmodule
