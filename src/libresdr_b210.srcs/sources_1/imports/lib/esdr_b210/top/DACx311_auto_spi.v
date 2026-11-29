//
// Copyright 2015 Ettus Research
// Copyright 2018 Ettus Research, a National Instruments Company
//
// SPDX-License-Identifier: LGPL-3.0-or-later
//
// Serial SPI controller for TI DAC5311/DAC6311/DAC7311/DAC8311 VCTCXO DACs.
// Uses a 16-bit frame: {PD1=0, PD0=0, D[13:0]} shifted MSB-first on the
// falling edge of SCLK while SYNC# is low.
//
// LibreSDR B220 Mini uses an 8-bit DAC5311IDCKR (DB13:DB6 = dat[15:8]).
// This module writes once after reset and thereafter only when the active
// DAC code bits change, keeping the SPI lines silent near the 40 MHz VCTCXO.
//
module DACx311_auto_spi #(
  parameter DAC_BITS = 8
)
(
  input clk,
  input reset,
  input [15:0] dat,
  output reg sclk,
  output reg mosi,
  output reg sync_n
);
  localparam [15:0] DAC_MASK = ((16'hFFFF << (16 - DAC_BITS)) & 16'hFFFF);

  // Transfer states
  localparam [4:0] READY = 5'd0;  // Idle, waiting for initial write or data change
  localparam [4:0] DCAPT = 5'd1;  // Capture new data and load shift register
  localparam [4:0] SYNCL = 5'd2;  // Assert SYNC# low and present MSB (PD1)
  localparam [4:0] SYNCH = 5'd18; // After 16th falling SCLK edge, deassert SYNC# high

  reg        init_done = 1'b0;
  reg [15:0] ldat      = 16'h0000;
  reg [15:0] shft      = 16'h0000;
  reg [4:0]  scnt      = READY;

  // Divide 200 MHz clk by 16 -> 12.5 MHz SCLK (DAC5311 max is 50 MHz).
  reg [3:0]  ccnt      = 4'd0;
  reg        sena      = 1'b0;
  reg        hena      = 1'b0;

  wire data_changed = ((dat & DAC_MASK) != (ldat & DAC_MASK));
  wire upd          = (~init_done | data_changed) & (scnt == READY);
  wire cena         = upd | (scnt != READY);
  wire sclk_go      = (scnt > SYNCL);

  always @(posedge clk) begin
    if (reset) begin
      ccnt <= 4'd0;
      sena <= 1'b0;
      hena <= 1'b0;
    end else if (cena) begin
      ccnt <= ccnt + 4'd1;
      sena <= (ccnt == 4'd15);
      hena <= (ccnt == 4'd8);
    end else begin
      ccnt <= 4'd0;
      sena <= 1'b0;
      hena <= 1'b0;
    end
  end

  always @(posedge clk) begin
    if (reset) begin
      init_done <= 1'b0;
      ldat      <= 16'h0000;
      shft      <= 16'h0000;
      scnt      <= READY;
      mosi      <= 1'b0;
      sync_n    <= 1'b1;
    end else if (sena) begin
      case (scnt)
        READY: begin
          sync_n <= 1'b1;
          if (upd)
            scnt <= DCAPT;
        end
        DCAPT: begin
          ldat      <= dat;
          init_done <= 1'b1;
          // Normal operation: PD1=0, PD0=0 followed by top 14 bits of dat
          shft      <= {2'b00, dat[15:2]};
          sync_n    <= 1'b1;
          scnt      <= SYNCL;
        end
        SYNCL: begin
          sync_n <= 1'b0;
          mosi   <= shft[15];
          shft   <= {shft[14:0], 1'b0};
          scnt   <= 5'd3;
        end
        SYNCH: begin
          sync_n <= 1'b1;
          scnt   <= READY;
        end
        default: begin
          sync_n <= 1'b0;
          mosi   <= shft[15];
          shft   <= {shft[14:0], 1'b0};
          scnt   <= scnt + 5'd1;
        end
      endcase
    end
  end

  always @(posedge clk) begin
    if (reset) begin
      sclk <= 1'b1;
    end else if (sena && (scnt == SYNCH)) begin
      sclk <= 1'b1;
    end else if (sena | hena) begin
      sclk <= sclk_go ? ~sclk : 1'b1;
    end
  end

endmodule
