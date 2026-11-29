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
// - MIMO TX captures radio_clk samples 1 full cat_clk cycle after each
//   radio_clk rising edge (deterministic phase lock to radio_clk_ce).
// - SISO TX selects radio 0 vs. radio 1 using hardware TX-active strobes
//   (tx0_active / tx1_active) rather than testing {tx_i0, tx_q0} != 0.
//

module libresdr_b205_io (
  input areset,
  input mimo,
  input tx0_active,
  input tx1_active,
  // Baseband sample interface
  output radio_clk,
  output radio_rst,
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

  BUFGCE bufgce_radio_clk (
    .I  (rx_clk),
    .CE (radio_clk_ce),
    .O  (radio_clk)
  );

  // Synchronize asynchronous reset into cat_clk and radio_clk domains
  wire cat_rst;
  synchronizer #(.STAGES(3), .INITIAL_VAL(1'b1)) synchronizer_cat_rst (
    .clk(cat_clk), .rst(areset), .in(1'b0), .out(cat_rst)
  );

  synchronizer #(.STAGES(3), .INITIAL_VAL(1'b1)) synchronizer_radio_rst (
    .clk(radio_clk), .rst(areset), .in(1'b0), .out(radio_rst)
  );

  // Synchronize MIMO control into the always-running cat_clk domain
  wire mimo_sync;
  synchronizer synchronizer_mimo (
    .clk(cat_clk), .rst(cat_rst), .in(mimo), .out(mimo_sync)
  );

  // Generate glitch-free /2 clock enable in MIMO mode; always enabled in SISO/reset
  always @(posedge cat_clk) begin
    if (cat_rst) begin
      radio_clk_ce <= 1'b1;
    end else if (mimo_sync) begin
      radio_clk_ce <= ~radio_clk_ce;
    end else begin
      radio_clk_ce <= 1'b1;
    end
  end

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
  reg        rx_frame_r;
  always @(posedge cat_clk) begin
    rx_i_r     <= rx_i;
    rx_q_r     <= rx_q;
    rx_frame_r <= rx_frame_rising;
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
      end else begin
        tx_i <= tx_i0;
        tx_q <= tx_q0;
      end
    end
  end

endmodule
