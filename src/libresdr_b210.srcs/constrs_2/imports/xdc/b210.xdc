# AD9361 CMOS DDR DATA_CLK (max 61.44 MHz -> 16.276 ns period, 8.138 ns half-period)
create_clock -period 16.276 -name CAT_DCLK_P [get_ports CAT_DCLK_P]

# VCTCXO DAC5311 SPI
set_property -dict {PACKAGE_PIN A18 IOSTANDARD LVCMOS33} [get_ports CLK_40M_DAC_nSYNC]
set_property -dict {PACKAGE_PIN A19 IOSTANDARD LVCMOS33} [get_ports CLK_40M_DAC_SCLK]
set_property -dict {PACKAGE_PIN A20 IOSTANDARD LVCMOS33} [get_ports CLK_40M_DAC_DIN]

# Reference clocks & PPS
set_property -dict {PACKAGE_PIN A13 IOSTANDARD LVCMOS33} [get_ports PPS_IN_EXT]
set_property -dict {PACKAGE_PIN C18 IOSTANDARD LVCMOS33} [get_ports CLK_40MHz_FPGA]
set_property -dict {PACKAGE_PIN D17 IOSTANDARD LVCMOS33} [get_ports CLKIN_10MHz]
set_property -dict {PACKAGE_PIN A14 IOSTANDARD LVCMOS33} [get_ports REF_CLK_REQ]

# Status LEDs (Bank 13, 3.3V, active-low)
set_property -dict {PACKAGE_PIN W10  IOSTANDARD LVCMOS33} [get_ports PPS_LED_inv]
set_property -dict {PACKAGE_PIN AB17 IOSTANDARD LVCMOS33} [get_ports REF_LOCKED_inv]
set_property -dict {PACKAGE_PIN V10  IOSTANDARD LVCMOS33} [get_ports LED_USER_B]
set_property -dict {PACKAGE_PIN W11  IOSTANDARD LVCMOS33} [get_ports REF_IS_10M_detect_inv]

# #### FX3 Lines ##############################################################
# GPIF Data lines (100 MHz synchronous Slave FIFO, 1.8V, SLEW FAST)
set_property -dict {PACKAGE_PIN C2 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[0]}]
set_property -dict {PACKAGE_PIN B1 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[1]}]
set_property -dict {PACKAGE_PIN A1 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[2]}]
set_property -dict {PACKAGE_PIN D2 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[3]}]
set_property -dict {PACKAGE_PIN F4 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[4]}]
set_property -dict {PACKAGE_PIN B2 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[5]}]
set_property -dict {PACKAGE_PIN D1 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[6]}]
set_property -dict {PACKAGE_PIN G4 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[7]}]
set_property -dict {PACKAGE_PIN E2 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[8]}]
set_property -dict {PACKAGE_PIN H2 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[9]}]
set_property -dict {PACKAGE_PIN E1 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[10]}]
set_property -dict {PACKAGE_PIN F1 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[11]}]
set_property -dict {PACKAGE_PIN F3 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[12]}]
set_property -dict {PACKAGE_PIN G2 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[13]}]
set_property -dict {PACKAGE_PIN J2 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[14]}]
set_property -dict {PACKAGE_PIN E3 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[15]}]
set_property -dict {PACKAGE_PIN L5 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[16]}]
set_property -dict {PACKAGE_PIN M5 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[17]}]
set_property -dict {PACKAGE_PIN M6 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[18]}]
set_property -dict {PACKAGE_PIN M2 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[19]}]
set_property -dict {PACKAGE_PIN M3 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[20]}]
set_property -dict {PACKAGE_PIN N5 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[21]}]
set_property -dict {PACKAGE_PIN M1 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[22]}]
set_property -dict {PACKAGE_PIN N4 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[23]}]
set_property -dict {PACKAGE_PIN P4 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[24]}]
set_property -dict {PACKAGE_PIN L6 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[25]}]
set_property -dict {PACKAGE_PIN N3 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[26]}]
set_property -dict {PACKAGE_PIN L4 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[27]}]
set_property -dict {PACKAGE_PIN K4 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[28]}]
set_property -dict {PACKAGE_PIN N2 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[29]}]
set_property -dict {PACKAGE_PIN P1 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[30]}]
set_property -dict {PACKAGE_PIN K3 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {GPIF_D[31]}]

set_property -dict {PACKAGE_PIN K1 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports IFCLK]
set_property -dict {PACKAGE_PIN H5 IOSTANDARD LVCMOS18} [get_ports FX3_EXTINT]

# FX3 CTRL (SLEW FAST on active 100 MHz control outputs; static slcs stays SLOW)
set_property -dict {PACKAGE_PIN G1 IOSTANDARD LVCMOS18 SLEW SLOW} [get_ports GPIF_CTL0]
set_property -dict {PACKAGE_PIN J1 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports GPIF_CTL1]
set_property -dict {PACKAGE_PIN J6 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports GPIF_CTL2]
set_property -dict {PACKAGE_PIN H4 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports GPIF_CTL3]
set_property -dict {PACKAGE_PIN H3 IOSTANDARD LVCMOS18} [get_ports GPIF_CTL4]
set_property -dict {PACKAGE_PIN J4 IOSTANDARD LVCMOS18} [get_ports GPIF_CTL5]
set_property -dict {PACKAGE_PIN K6 IOSTANDARD LVCMOS18} [get_ports GPIF_CTL6]
set_property -dict {PACKAGE_PIN G3 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports GPIF_CTL7]
set_property -dict {PACKAGE_PIN P5 IOSTANDARD LVCMOS18} [get_ports GPIF_CTL8]
set_property -dict {PACKAGE_PIN J5 IOSTANDARD LVCMOS18} [get_ports GPIF_CTL9]
set_property -dict {PACKAGE_PIN K2 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports GPIF_CTL11]
set_property -dict {PACKAGE_PIN L1 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports GPIF_CTL12]

# Debug UART / FP GPIO [9:8]
set_property -dict {PACKAGE_PIN AB15 IOSTANDARD LVCMOS33} [get_ports FPGA_RXD0]
set_property -dict {PACKAGE_PIN AA14 IOSTANDARD LVCMOS33} [get_ports FPGA_TXD0]

# Front-panel GPIO [7:0]
set_property -dict {PACKAGE_PIN AA9  IOSTANDARD LVCMOS33 SLEW SLOW} [get_ports {fp_gpio[0]}]
set_property -dict {PACKAGE_PIN AA10 IOSTANDARD LVCMOS33 SLEW SLOW} [get_ports {fp_gpio[1]}]
set_property -dict {PACKAGE_PIN AB10 IOSTANDARD LVCMOS33 SLEW SLOW} [get_ports {fp_gpio[2]}]
set_property -dict {PACKAGE_PIN AA11 IOSTANDARD LVCMOS33 SLEW SLOW} [get_ports {fp_gpio[3]}]
set_property -dict {PACKAGE_PIN AB11 IOSTANDARD LVCMOS33 SLEW SLOW} [get_ports {fp_gpio[4]}]
set_property -dict {PACKAGE_PIN AB12 IOSTANDARD LVCMOS33 SLEW SLOW} [get_ports {fp_gpio[5]}]
set_property -dict {PACKAGE_PIN AA13 IOSTANDARD LVCMOS33 SLEW SLOW} [get_ports {fp_gpio[6]}]
set_property -dict {PACKAGE_PIN AB13 IOSTANDARD LVCMOS33 SLEW SLOW} [get_ports {fp_gpio[7]}]

# RF Port RGB LEDs (Bank 16, 3.3V, active-low)
set_property -dict {PACKAGE_PIN B15 IOSTANDARD LVCMOS33} [get_ports LED_RX1_inv]
set_property -dict {PACKAGE_PIN E19 IOSTANDARD LVCMOS33} [get_ports LED_RX2_inv]
set_property -dict {PACKAGE_PIN A15 IOSTANDARD LVCMOS33} [get_ports LED_TXRX1_TX_inv]
set_property -dict {PACKAGE_PIN D20 IOSTANDARD LVCMOS33} [get_ports LED_TXRX2_RX_inv]
set_property -dict {PACKAGE_PIN B13 IOSTANDARD LVCMOS33} [get_ports LED_TXRX1_RX_inv]
set_property -dict {PACKAGE_PIN C20 IOSTANDARD LVCMOS33} [get_ports LED_TXRX2_TX_inv]

set_property -dict {PACKAGE_PIN B16 IOSTANDARD LVCMOS33} [get_ports LED_RX1_R]
set_property -dict {PACKAGE_PIN D15 IOSTANDARD LVCMOS33} [get_ports LED_RX1_B]
set_property -dict {PACKAGE_PIN D19 IOSTANDARD LVCMOS33} [get_ports LED_RX2_R]
set_property -dict {PACKAGE_PIN C19 IOSTANDARD LVCMOS33} [get_ports LED_RX2_B]
set_property -dict {PACKAGE_PIN C13 IOSTANDARD LVCMOS33} [get_ports LED_TXRX1_B]
set_property -dict {PACKAGE_PIN F20 IOSTANDARD LVCMOS33} [get_ports LED_TXRX2_B]

# AD9361 Control & SPI (Bank 15 & Bank 14, 1.8V)
set_property -dict {PACKAGE_PIN G13 IOSTANDARD LVCMOS18 SLEW SLOW} [get_ports CAT_RESETn]
set_property -dict {PACKAGE_PIN J14 IOSTANDARD LVCMOS18 SLEW SLOW} [get_ports CAT_EN_AGC]
set_property -dict {PACKAGE_PIN L15 IOSTANDARD LVCMOS18 SLEW SLOW} [get_ports CAT_EN]
set_property -dict {PACKAGE_PIN H13 IOSTANDARD LVCMOS18 SLEW SLOW} [get_ports CAT_TXnRX]
set_property -dict {PACKAGE_PIN H15 IOSTANDARD LVCMOS18 SLEW SLOW} [get_ports CAT_SYNC]

set_property -dict {PACKAGE_PIN H14 IOSTANDARD LVCMOS18 SLEW SLOW PULLTYPE PULLUP} [get_ports CAT_SPI_EN]
set_property -dict {PACKAGE_PIN G15 IOSTANDARD LVCMOS18 SLEW SLOW} [get_ports CAT_SPI_CLK]
set_property -dict {PACKAGE_PIN G16 IOSTANDARD LVCMOS18} [get_ports CAT_SPI_DO]
set_property -dict {PACKAGE_PIN K14 IOSTANDARD LVCMOS18 SLEW SLOW} [get_ports CAT_SPI_DI]

set_property -dict {PACKAGE_PIN M13 IOSTANDARD LVCMOS18} [get_ports {CAT_CTL_OUT[0]}]
set_property -dict {PACKAGE_PIN J15 IOSTANDARD LVCMOS18} [get_ports {CAT_CTL_OUT[1]}]
set_property -dict {PACKAGE_PIN L13 IOSTANDARD LVCMOS18} [get_ports {CAT_CTL_OUT[2]}]
set_property -dict {PACKAGE_PIN L16 IOSTANDARD LVCMOS18} [get_ports {CAT_CTL_OUT[3]}]
set_property -dict {PACKAGE_PIN K16 IOSTANDARD LVCMOS18} [get_ports {CAT_CTL_OUT[4]}]
set_property -dict {PACKAGE_PIN L14 IOSTANDARD LVCMOS18} [get_ports {CAT_CTL_OUT[5]}]
set_property -dict {PACKAGE_PIN J16 IOSTANDARD LVCMOS18} [get_ports {CAT_CTL_OUT[6]}]
set_property -dict {PACKAGE_PIN K13 IOSTANDARD LVCMOS18} [get_ports {CAT_CTL_OUT[7]}]

set_property -dict {PACKAGE_PIN AA21 IOSTANDARD LVCMOS18 SLEW SLOW} [get_ports {CAT_CTL_IN[0]}]
set_property -dict {PACKAGE_PIN AA20 IOSTANDARD LVCMOS18 SLEW SLOW} [get_ports {CAT_CTL_IN[1]}]
set_property -dict {PACKAGE_PIN M17  IOSTANDARD LVCMOS18 SLEW SLOW} [get_ports {CAT_CTL_IN[2]}]
set_property -dict {PACKAGE_PIN Y21  IOSTANDARD LVCMOS18 SLEW SLOW} [get_ports {CAT_CTL_IN[3]}]

# AD9361 TX Bus P1 (Bank 15, 1.8V, 61.44 MHz DDR, SLEW FAST)
set_property -dict {PACKAGE_PIN G18 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {CAT_P1_D[0]}]
set_property -dict {PACKAGE_PIN G17 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {CAT_P1_D[1]}]
set_property -dict {PACKAGE_PIN H22 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {CAT_P1_D[2]}]
set_property -dict {PACKAGE_PIN J22 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {CAT_P1_D[3]}]
set_property -dict {PACKAGE_PIN G20 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {CAT_P1_D[4]}]
set_property -dict {PACKAGE_PIN H20 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {CAT_P1_D[5]}]
set_property -dict {PACKAGE_PIN K22 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {CAT_P1_D[6]}]
set_property -dict {PACKAGE_PIN K21 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {CAT_P1_D[7]}]
set_property -dict {PACKAGE_PIN H18 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {CAT_P1_D[8]}]
set_property -dict {PACKAGE_PIN H17 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {CAT_P1_D[9]}]
set_property -dict {PACKAGE_PIN L21 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {CAT_P1_D[10]}]
set_property -dict {PACKAGE_PIN M21 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports {CAT_P1_D[11]}]

# AD9361 RX Bus P0 (Bank 15, 1.8V)
set_property -dict {PACKAGE_PIN M22 IOSTANDARD LVCMOS18} [get_ports {CAT_P0_D[0]}]
set_property -dict {PACKAGE_PIN N22 IOSTANDARD LVCMOS18} [get_ports {CAT_P0_D[1]}]
set_property -dict {PACKAGE_PIN M16 IOSTANDARD LVCMOS18} [get_ports {CAT_P0_D[2]}]
set_property -dict {PACKAGE_PIN M15 IOSTANDARD LVCMOS18} [get_ports {CAT_P0_D[3]}]
set_property -dict {PACKAGE_PIN M20 IOSTANDARD LVCMOS18} [get_ports {CAT_P0_D[4]}]
set_property -dict {PACKAGE_PIN N20 IOSTANDARD LVCMOS18} [get_ports {CAT_P0_D[5]}]
set_property -dict {PACKAGE_PIN L18 IOSTANDARD LVCMOS18} [get_ports {CAT_P0_D[6]}]
set_property -dict {PACKAGE_PIN M18 IOSTANDARD LVCMOS18} [get_ports {CAT_P0_D[7]}]
set_property -dict {PACKAGE_PIN N19 IOSTANDARD LVCMOS18} [get_ports {CAT_P0_D[8]}]
set_property -dict {PACKAGE_PIN N18 IOSTANDARD LVCMOS18} [get_ports {CAT_P0_D[9]}]
set_property -dict {PACKAGE_PIN J17 IOSTANDARD LVCMOS18} [get_ports {CAT_P0_D[10]}]
set_property -dict {PACKAGE_PIN K17 IOSTANDARD LVCMOS18} [get_ports {CAT_P0_D[11]}]

# AD9361 Clocks & Frame Syncs (Bank 15, 1.8V, SLEW FAST on TX outputs)
set_property -dict {PACKAGE_PIN J20 IOSTANDARD LVCMOS18} [get_ports CAT_DCLK_P]
set_property -dict {PACKAGE_PIN K18 IOSTANDARD LVCMOS18} [get_ports CAT_RX_FR_P]
set_property -dict {PACKAGE_PIN J19 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports CAT_TX_FR_P]
set_property -dict {PACKAGE_PIN L19 IOSTANDARD LVCMOS18 SLEW FAST} [get_ports CAT_FBCLK_P]

# RF Hardware Control (Bank 16, 3.3V)
set_property -dict {PACKAGE_PIN B22 IOSTANDARD LVCMOS33} [get_ports SFDX1_RX]
set_property -dict {PACKAGE_PIN B21 IOSTANDARD LVCMOS33} [get_ports SFDX1_TX]
set_property -dict {PACKAGE_PIN E21 IOSTANDARD LVCMOS33} [get_ports SFDX2_RX]
set_property -dict {PACKAGE_PIN D22 IOSTANDARD LVCMOS33} [get_ports SFDX2_TX]
set_property -dict {PACKAGE_PIN C22 IOSTANDARD LVCMOS33} [get_ports SRX1_RX]
set_property -dict {PACKAGE_PIN A21 IOSTANDARD LVCMOS33} [get_ports SRX1_TX]
set_property -dict {PACKAGE_PIN D21 IOSTANDARD LVCMOS33} [get_ports SRX2_RX]
set_property -dict {PACKAGE_PIN E22 IOSTANDARD LVCMOS33} [get_ports SRX2_TX]

set_property -dict {PACKAGE_PIN A16 IOSTANDARD LVCMOS33} [get_ports tx_enable1]
set_property -dict {PACKAGE_PIN G22 IOSTANDARD LVCMOS33} [get_ports tx_enable2]

# 1.8V I2C EEPROM pins (Bank 14, tri-stated in RTL)
set_property -dict {PACKAGE_PIN W22 IOSTANDARD LVCMOS18} [get_ports scl]
set_property -dict {PACKAGE_PIN W21 IOSTANDARD LVCMOS18} [get_ports sda]

# Configuration bank 0 voltage (schematics/miniRev0.pdf p.12: VCCO_0=+1.8V, CFGBVS_0=GND)
set_property CFGBVS GND [current_design]
set_property CONFIG_VOLTAGE 1.8 [current_design]

# Bitstream compression
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]

# Scoped CDC constraints (cell/pin-level only; no blanket clock-pair exceptions).
# Notes:
# - cat_clk (BUFG) and radio_clk (BUFGCE) are synchronous descendants of CAT_DCLK_P
#   and remain fully timed together so MIMO RX/TX data paths receive full STA.
# - bus_clk (100 MHz, CLKOUT1) and ref_pll_clk (200 MHz, CLKOUT2) come from the same
#   gen_clks MMCM and remain synchronously timed.
# - Dual-clock FIFOs (fifo_4k_2clk / fifo_short_2clk) carry their own scoped XPM CDC
#   (xpm_cdc_gray set_max_delay/set_bus_skew, xpm_cdc_async_rst) and LUTRAM constraints.

# 1. Ettus synchronizer / reset_sync / axi_fifo_2clk reset synchronizer entry pins
#    (matches synchronizer.v FALSE_PATH_TO_IN == 1 convention; keeps synchronous R/S
#    pins and all subsequent synchronizer stages fully timed).
set_false_path -to [get_pins -hierarchical -filter {NAME =~ */synchronizer_false_path/stages[0].value_reg[0][*]/D}]

# 2. Async-assert / sync-deassert reset synchronizer for AD9361 cat_clk I/O
#    (libresdr_b205_io.v: cat_rst_async[2:0] FDPE ASYNC_REG chain; PRE is driven by
#    registered bus_clk flop cat_io_arst_r, while the D shift chain stays timed in cat_clk).
set_false_path -to [get_pins -hierarchical -filter {NAME =~ */cat_rst_async_reg[*]/PRE}]

# 3. First-stage ASYNC_REG synchronizers for asynchronous external reference & lock inputs
#    (CLKIN_10MHz -> clk10m_sync[0] in ref_pll_clk; CAT_CTL_OUT[7:6] -> lock_state[1:0]
#    in bus_clk; PPS_IN_EXT uses u_sync_pps_ext covered by rule 1 above, and
#    u_b205_ref_pll/refsmp is driven synchronously in ref_pll_clk by clk10m_sync[1]/pps_ext).
set_false_path -to [get_pins {clk10m_sync_reg[0]/D}]
set_false_path -to [get_pins -hierarchical -filter {NAME =~ */lock_state_reg[*]/D}]

# =============================================================================
# FX3 GPIF-II 100 MHz Synchronous Slave FIFO I/O Timing (CYUSB3014, 1.8 V)
# =============================================================================
# IFCLK is forwarded from gen_clks CLKOUT4 (clk_out4_100_ifclk, 100 MHz,
# phase 288.0 deg = -2.000 ns lead ahead of bus_clk/gpif_clk) via ODDR_inst,
# deskewing the XC7A200T-2 ODDR+OBUF (SLEW FAST) insertion delay (1.08..2.30 ns)
# and centering both FX3->FPGA and FPGA->FX3 (including OLOGICE2 TFF) hold/setup
# eyes at the FX3 PCLK pin. Without deskew, 0-deg IFCLK violates both FX3->FPGA
# setup (-0.72 ns) and FPGA->FX3 hold (-0.84 ns) even with full IOB packing.
create_generated_clock -name IFCLK \
    -source [get_pins ODDR_inst/C] \
    -divide_by 1 \
    [get_ports IFCLK]

# Because IFCLK leads gpif_clk by 2.000 ns (rise @ 8.000 ns vs gpif_clk @ 0/10 ns),
# FX3->FPGA inputs launched at IFCLK rise (8.000 ns) arrive after ODDR + t_CO + IBUF
# (~18.5 ns slow) and are captured on the next full-cycle gpif_clk edge (20.0 ns),
# with hold checked against the preceding gpif_clk edge (10.0 ns).
set_multicycle_path -setup 2 \
    -from [get_clocks IFCLK] \
    -to   [get_clocks -of_objects [get_pins u_gen_clocks_main/clk_out2_100_bus]]
set_multicycle_path -hold 0 \
    -from [get_clocks IFCLK] \
    -to   [get_clocks -of_objects [get_pins u_gen_clocks_main/clk_out2_100_bus]]

# FX3 -> FPGA inputs (CYUSB3014 100 MHz sync mode + compact PCB round-trip 0.10..0.30 ns):
# - GPIF_D[31:0]: t_CO max = 7.0 ns (+0.30 ns PCB = 7.300 ns), t_DOH min = 2.0 ns (+0.10 ns = 2.100 ns)
# - GPIF_CTL4/5 (FLAGA/FLAGB): t_CO max = 7.0 ns (+0.30 ns = 7.300 ns), min = 1.500 ns (per AN65974)
set_input_delay -clock IFCLK -max 7.300 [get_ports {GPIF_D[*]}]
set_input_delay -clock IFCLK -min 2.100 [get_ports {GPIF_D[*]}]
set_input_delay -clock IFCLK -max 7.300 [get_ports {GPIF_CTL4 GPIF_CTL5}]
set_input_delay -clock IFCLK -min 1.500 [get_ports {GPIF_CTL4 GPIF_CTL5}]

# FPGA -> FX3 outputs (CYUSB3014 100 MHz sync mode + +/-0.20 ns PCB trace skew):
# - t_DS/t_AS/t_WRS/t_RDS/t_PES = 2.0 ns (+0.20 ns skew = 2.200 ns)
# - t_DH/t_AH/t_WRH/t_RDH/t_PEH = 0.5 ns (+0.20 ns skew -> -min -0.700 ns)
set_output_delay -clock IFCLK -max  2.200 [get_ports {GPIF_D[*] GPIF_CTL1 GPIF_CTL2 GPIF_CTL3 GPIF_CTL7 GPIF_CTL11 GPIF_CTL12}]
set_output_delay -clock IFCLK -min -0.700 [get_ports {GPIF_D[*] GPIF_CTL1 GPIF_CTL2 GPIF_CTL3 GPIF_CTL7 GPIF_CTL11 GPIF_CTL12}]

# =============================================================================
# AD9361 61.44 MHz 1.8 V CMOS DDR I/O Timing (UHD 0x006=0x0F / 0x007=0x0F)
# =============================================================================
# Forwarded TX feedback clock (CAT_FBCLK_P) from u_libresdr_b210_io/oddr_clk.
create_generated_clock -name CAT_FBCLK_P \
    -source [get_pins u_libresdr_b210_io/oddr_clk/C] \
    -divide_by 1 \
    [get_ports CAT_FBCLK_P]

# AD9361 RX (edge-aligned at 0x006=0x00; UHD B210 programs 0x006=0x0F -> ~4.5 ns
# nominal data delay, modeled as 4.25..4.75 ns across PVT, plus +/-0.15 ns PCB
# trace skew; datasheet t_DDRX = 0..1.5 ns, t_DDDV = 0..1.0 ns).
# CAT_DCLK_P -> IBUF -> BUFG -> IDDR clock insertion is 2.06..4.36 ns, so UHD's
# ~4.5 ns RX data delay centers the eye across the IDDR capture window cleanly
# without requiring IDELAYE2.
set_input_delay -clock CAT_DCLK_P             -max 6.400 [get_ports {CAT_P0_D[*]}]
set_input_delay -clock CAT_DCLK_P             -min 4.100 [get_ports {CAT_P0_D[*]}]
set_input_delay -clock CAT_DCLK_P -clock_fall -max 6.400 [get_ports {CAT_P0_D[*]}] -add_delay
set_input_delay -clock CAT_DCLK_P -clock_fall -min 4.100 [get_ports {CAT_P0_D[*]}] -add_delay

set_input_delay -clock CAT_DCLK_P             -max 5.900 [get_ports CAT_RX_FR_P]
set_input_delay -clock CAT_DCLK_P             -min 4.100 [get_ports CAT_RX_FR_P]
set_input_delay -clock CAT_DCLK_P -clock_fall -max 5.900 [get_ports CAT_RX_FR_P] -add_delay
set_input_delay -clock CAT_DCLK_P -clock_fall -min 4.100 [get_ports CAT_RX_FR_P] -add_delay

# AD9361 TX (FPGA drives CAT_P1_D and CAT_TX_FR_P edge-aligned with CAT_FBCLK_P
# via matched ODDRs; UHD B210 programs 0x007=0x0F -> ~4.5 ns internal TX data
# delay, modeled as 4.25..4.75 ns across PVT; datasheet t_STx = 1.0 ns, t_HTx = 0.0 ns;
# +/-0.15 ns PCB skew -> effective setup = 4.75+1.0+0.15 = 5.900 ns,
# effective hold = -(0.0 - 4.25) - 0.15 -> -min +4.100 ns).
set_output_delay -clock CAT_FBCLK_P             -max 5.900 [get_ports {CAT_P1_D[*] CAT_TX_FR_P}]
set_output_delay -clock CAT_FBCLK_P             -min 4.100 [get_ports {CAT_P1_D[*] CAT_TX_FR_P}]
set_output_delay -clock CAT_FBCLK_P -clock_fall -max 5.900 [get_ports {CAT_P1_D[*] CAT_TX_FR_P}] -add_delay
set_output_delay -clock CAT_FBCLK_P -clock_fall -min 4.100 [get_ports {CAT_P1_D[*] CAT_TX_FR_P}] -add_delay

# =============================================================================
# Slow / Asynchronous I/O Ports
# =============================================================================
# Pair nominal boundary delays (-min 0.000 / -max 1.000 ns) in each port's
# clock domain with explicit set_false_path so Vivado TIMING-18, XDCH-2, and
# check_timing all report 0 unconstrained or degenerate I/O ports without
# over-constraining slow or asynchronous external interfaces.

# radio_clk domain (CAT_DCLK_P): IOB-packed RF switches, RF port LEDs, FP GPIO
set_output_delay -clock CAT_DCLK_P -min 0.000 [get_ports {SFDX1_RX SFDX1_TX SFDX2_RX SFDX2_TX SRX1_RX SRX1_TX SRX2_RX SRX2_TX}]
set_output_delay -clock CAT_DCLK_P -max 1.000 [get_ports {SFDX1_RX SFDX1_TX SFDX2_RX SFDX2_TX SRX1_RX SRX1_TX SRX2_RX SRX2_TX}]
set_output_delay -clock CAT_DCLK_P -min 0.000 [get_ports {LED_RX1_inv LED_RX2_inv LED_TXRX1_RX_inv LED_TXRX1_TX_inv LED_TXRX2_RX_inv LED_TXRX2_TX_inv}]
set_output_delay -clock CAT_DCLK_P -max 1.000 [get_ports {LED_RX1_inv LED_RX2_inv LED_TXRX1_RX_inv LED_TXRX1_TX_inv LED_TXRX2_RX_inv LED_TXRX2_TX_inv}]
set_input_delay  -clock CAT_DCLK_P -min 0.000 [get_ports {fp_gpio[*] FPGA_RXD0 FPGA_TXD0}]
set_input_delay  -clock CAT_DCLK_P -max 1.000 [get_ports {fp_gpio[*] FPGA_RXD0 FPGA_TXD0}]
set_output_delay -clock CAT_DCLK_P -min 0.000 [get_ports {fp_gpio[*] FPGA_RXD0 FPGA_TXD0}]
set_output_delay -clock CAT_DCLK_P -max 1.000 [get_ports {fp_gpio[*] FPGA_RXD0 FPGA_TXD0}]
set_false_path -to   [get_ports {SFDX1_RX SFDX1_TX SFDX2_RX SFDX2_TX SRX1_RX SRX1_TX SRX2_RX SRX2_TX}]
set_false_path -to   [get_ports {LED_RX1_inv LED_RX2_inv LED_TXRX1_RX_inv LED_TXRX1_TX_inv LED_TXRX2_RX_inv LED_TXRX2_TX_inv}]
set_false_path -from [get_ports {fp_gpio[*] FPGA_RXD0 FPGA_TXD0}]
set_false_path -to   [get_ports {fp_gpio[*] FPGA_RXD0 FPGA_TXD0}]

# bus_clk domain (100 MHz): slow AD9361 SPI/reset, PA enables, PPS LED, async inputs
set_input_delay  -clock [get_clocks -of_objects [get_pins u_gen_clocks_main/clk_out2_100_bus]] -min 0.000 [get_ports {CAT_SPI_DO CAT_CTL_OUT[6] CAT_CTL_OUT[7]}]
set_input_delay  -clock [get_clocks -of_objects [get_pins u_gen_clocks_main/clk_out2_100_bus]] -max 1.000 [get_ports {CAT_SPI_DO CAT_CTL_OUT[6] CAT_CTL_OUT[7]}]
set_output_delay -clock [get_clocks -of_objects [get_pins u_gen_clocks_main/clk_out2_100_bus]] -min 0.000 [get_ports {CAT_RESETn CAT_SPI_CLK CAT_SPI_DI CAT_SPI_EN PPS_LED_inv tx_enable1 tx_enable2}]
set_output_delay -clock [get_clocks -of_objects [get_pins u_gen_clocks_main/clk_out2_100_bus]] -max 1.000 [get_ports {CAT_RESETn CAT_SPI_CLK CAT_SPI_DI CAT_SPI_EN PPS_LED_inv tx_enable1 tx_enable2}]
set_false_path -from [get_ports {CAT_SPI_DO CAT_CTL_OUT[6] CAT_CTL_OUT[7] GPIF_CTL6 GPIF_CTL8 GPIF_CTL9}]
set_false_path -to   [get_ports {CAT_RESETn CAT_SPI_CLK CAT_SPI_DI CAT_SPI_EN PPS_LED_inv tx_enable1 tx_enable2}]

# ref_pll_clk domain (200 MHz): async 10 MHz / 1 PPS inputs, slow DAC5311 SPI, status LEDs
set_input_delay  -clock [get_clocks -of_objects [get_pins u_gen_clocks_main/clk_out3_200_ref_pll]] -min 0.000 [get_ports {PPS_IN_EXT CLKIN_10MHz}]
set_input_delay  -clock [get_clocks -of_objects [get_pins u_gen_clocks_main/clk_out3_200_ref_pll]] -max 1.000 [get_ports {PPS_IN_EXT CLKIN_10MHz}]
set_output_delay -clock [get_clocks -of_objects [get_pins u_gen_clocks_main/clk_out3_200_ref_pll]] -min 0.000 [get_ports {CLK_40M_DAC_DIN CLK_40M_DAC_SCLK CLK_40M_DAC_nSYNC LED_USER_B REF_IS_10M_detect_inv REF_LOCKED_inv}]
set_output_delay -clock [get_clocks -of_objects [get_pins u_gen_clocks_main/clk_out3_200_ref_pll]] -max 1.000 [get_ports {CLK_40M_DAC_DIN CLK_40M_DAC_SCLK CLK_40M_DAC_nSYNC LED_USER_B REF_IS_10M_detect_inv REF_LOCKED_inv}]
set_false_path -from [get_ports {PPS_IN_EXT CLKIN_10MHz}]
set_false_path -to   [get_ports {CLK_40M_DAC_DIN CLK_40M_DAC_SCLK CLK_40M_DAC_nSYNC LED_USER_B REF_IS_10M_detect_inv REF_LOCKED_inv}]
