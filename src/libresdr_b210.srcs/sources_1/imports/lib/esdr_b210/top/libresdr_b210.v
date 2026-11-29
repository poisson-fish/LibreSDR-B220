`default_nettype none
module libresdr_b210 #(
        parameter [22:0] PA_STAGGER_CYCLES = 23'd5_000_000 // 50 ms @ 100 MHz bus_clk
) (
        // AD936x - SPI Interface:
        output wire             CAT_SPI_EN      ,  // Enable
        input  wire             CAT_SPI_DO      ,  // MISO
        output wire             CAT_SPI_DI      ,  // MOSI
        output wire             CAT_SPI_CLK     ,  // SPI Clk

        // AD936x - Control:
        output wire             CAT_EN          ,
        output wire             CAT_EN_AGC      ,
        output wire             CAT_RESETn      ,
        output wire             CAT_TXnRX       ,
        output wire             CAT_SYNC        ,
        output wire [3:0]       CAT_CTL_IN      , // These should be outputs
        input  wire [7:0]       CAT_CTL_OUT     , // MUST BE INPUT

        // AD936x - Data:
        input  wire             CAT_DCLK_P      , // Clock from AD936x (RX)
        output wire             CAT_FBCLK_P     , // Clock to AD936x (TX)
        input  wire [11:0]      CAT_P0_D        , // RX data is on Port 0
        output wire [11:0]      CAT_P1_D        , // TX data is on Port 1
        input  wire             CAT_RX_FR_P     ,
        output wire             CAT_TX_FR_P     ,

        // GPIF, FX3 Slave FIFO
        output wire             IFCLK, // pclk
        input  wire             FX3_EXTINT,
        output wire             GPIF_CTL0, // n_slcs
        output wire             GPIF_CTL1, // n_slwr
        output wire             GPIF_CTL2, // n_sloe
        output wire             GPIF_CTL3, // n_slrd
        output wire             GPIF_CTL7, // n_pktend
        input  wire             GPIF_CTL4, // slfifo_flags[0]
        input  wire             GPIF_CTL5, // slfifo_flags[1]
        input  wire             GPIF_CTL6, // Serial settings bus from FX3. SDA
        input  wire             GPIF_CTL8, // Serial settings bus from FX3. SCL
        output wire             GPIF_CTL11, // slfifo_addr[1]
        output wire             GPIF_CTL12, // slfifo_addr[0]
        inout  wire [31:0]      GPIF_D,
        input  wire             GPIF_CTL9, // global_reset

        // UART / extra FP GPIO [9:8]
        inout  wire             FPGA_RXD0,
        inout  wire             FPGA_TXD0,

        // Always-on 40 MHz VCTCXO clock:
        input  wire             CLK_40MHz_FPGA  ,

        // External 1 PPS and 10 MHz reference inputs (shared MMCX jack RF1):
        input  wire             PPS_IN_EXT      , // Active-low via inverting Schmitt U4 (SN74AHC1G14DBVR)
        input  wire             CLKIN_10MHz     , // AC-coupled via U5 (SN74AHC1G14DBVR)
        output wire             REF_CLK_REQ     ,

        // Status LEDs (active-low):
        output wire             PPS_LED_inv           , // LED2 Green (W10)
        output wire             REF_LOCKED_inv        , // LED1 Blue  (AB17, EXTCLK-LOCK)
        output wire             REF_IS_10M_detect_inv , // LED2 Red   (W11)

        // RF Port LEDs (active-low):
        output wire             LED_RX1_inv,
        output wire             LED_RX2_inv,
        output wire             LED_TXRX1_RX_inv,
        output wire             LED_TXRX1_TX_inv,
        output wire             LED_TXRX2_RX_inv,
        output wire             LED_TXRX2_TX_inv,

        output wire             LED_RX1_R,
        output wire             LED_RX1_B,

        output wire             LED_RX2_R,
        output wire             LED_RX2_B,

        output wire             LED_TXRX1_B,
        output wire             LED_TXRX2_B,

        output wire             LED_USER_B,             // LED2 Blue  (V10, USER_LED_B)

`ifdef TARGET_B210
        inout  wire [7:0]       fp_gpio,
`endif

        // Clock disciplining DAC5311 SPI controls
        output wire             CLK_40M_DAC_nSYNC,
        output wire             CLK_40M_DAC_SCLK ,
        output wire             CLK_40M_DAC_DIN  ,

        // Onboard 1.8V I2C EEPROM (U8 24AA128T-I/MNY) - left cleanly tri-stated
        inout  wire             scl,
        inout  wire             sda,

        // RF Hardware Control (SKY13351-378LF switches + TPS22810 PA load switches)
        output wire             SFDX1_RX,
        output wire             SFDX1_TX,
        output wire             SFDX2_RX,
        output wire             SFDX2_TX,
        output wire             SRX1_RX,
        output wire             SRX1_TX,
        output wire             SRX2_RX,
        output wire             SRX2_TX,

        output wire             tx_enable1,
        output wire             tx_enable2
    );

    wire reset_global = GPIF_CTL9;

    // Clocks (declared before instantiation for strict `default_nettype none compliance)
    wire int_40mhz;
    wire gpif_clk;
    wire gpif_ifclk;
    wire bus_clk;
    wire ref_pll_clk;
    wire radio_clk;
    wire locked;

    ///////////////////////////////////////////////////////////////////////
    // Generate internal clocks from always-on 40 MHz VCTCXO
    ///////////////////////////////////////////////////////////////////////
    gen_clks u_gen_clocks_main (
        .clk_out1_40_int      (int_40mhz),
        .clk_out2_100_bus     (gpif_clk),
        .clk_out3_200_ref_pll (ref_pll_clk),
        .clk_out4_100_ifclk   (gpif_ifclk),
        .reset                (reset_global),
        .locked               (locked),
        .clk_in1_40           (CLK_40MHz_FPGA)
    );

    // Bus Clock and GPIF Clock both share the same 100 MHz clock.
    assign bus_clk = gpif_clk;

    // Leave the 1.8V EEPROM I2C bus cleanly high-Z (board R8/R9 5.1k pull-ups hold idle high).
    // The upstream encpy/iic DRM block sent 1-byte addresses to the 2-byte 24AA128T-I/MNY
    // and attempted writes on every boot; removing it also reclaims AES-128 LUTs and power.
    assign scl = 1'bz;
    assign sda = 1'bz;

    ///////////////////////////////////////////////////////////////////////
    // Clock ready delay & synchronous reset generation
    ///////////////////////////////////////////////////////////////////////
    reg [15:0] clocks_ready_count;
    reg        clocks_ready;
    always @(posedge bus_clk or negedge locked) begin
        if (!locked) begin
            clocks_ready_count <= 16'b0;
            clocks_ready       <= 1'b0;
        end else if (!clocks_ready) begin
            clocks_ready_count <= clocks_ready_count + 16'd1;
            clocks_ready       <= (clocks_ready_count == 16'hffff);
        end
    end

    wire bus_rst, gpif_rst, radio_rst, ref_pll_rst;
    reset_sync radio_sync   (.clk(radio_clk),   .reset_in(!clocks_ready), .reset_out(radio_rst));
    reset_sync bus_sync     (.clk(bus_clk),     .reset_in(!clocks_ready), .reset_out(bus_rst));
    reset_sync ref_pll_sync (.clk(ref_pll_clk), .reset_in(!clocks_ready), .reset_out(ref_pll_rst));
    reset_sync gpif_sync    (.clk(gpif_clk),    .reset_in(!clocks_ready), .reset_out(gpif_rst));

    ///////////////////////////////////////////////////////////////////////
    // Reference Clock (10 MHz / 1 PPS) & UHD Time Source (PPS) Routing
    ///////////////////////////////////////////////////////////////////////
    wire [1:0] pps_select;
    wire       pps_fpga_int;
    wire       ext_ref_locked;
    wire       lpps;
    wire       is10meg;

    // Digital 10 MHz presence detector in the 200 MHz ref_pll_clk domain.
    // Replaces the resetless clk_wiz_0 MMCM (which sat at Artix-7's 10 MHz F_INMIN
    // floor and injected ~596 ps pk-pk jitter before dividing back down to 10 MHz).
    (* ASYNC_REG = "TRUE" *) reg [2:0] clk10m_sync;
    reg [5:0]  clk10m_per_cnt;
    reg [7:0]  clk10m_good_cnt;
    reg        clk10m_present;
    wire       clk10m_rising = (clk10m_sync[2:1] == 2'b01);

    always @(posedge ref_pll_clk) begin
        if (ref_pll_rst) begin
            clk10m_sync     <= 3'b000;
            clk10m_per_cnt  <= 6'd0;
            clk10m_good_cnt <= 8'd0;
            clk10m_present  <= 1'b0;
        end else begin
            clk10m_sync <= {clk10m_sync[1:0], CLKIN_10MHz};
            if (clk10m_rising) begin
                clk10m_per_cnt <= 6'd1;
                if ((clk10m_per_cnt >= 6'd18) && (clk10m_per_cnt <= 6'd22)) begin
                    if (clk10m_good_cnt == 8'd255)
                        clk10m_present <= 1'b1;
                    else
                        clk10m_good_cnt <= clk10m_good_cnt + 8'd1;
                end else begin
                    clk10m_good_cnt <= 8'd0;
                    clk10m_present  <= 1'b0;
                end
            end else if (clk10m_per_cnt >= 6'd32) begin
                clk10m_good_cnt <= 8'd0;
                clk10m_present  <= 1'b0;
            end else begin
                clk10m_per_cnt <= clk10m_per_cnt + 6'd1;
            end
        end
    end

    // U4 (SN74AHC1G14DBVR) on shared external reference jack RF1 is an inverting
    // Schmitt trigger (Y = ~A): idle 0 V -> PPS_IN_EXT = 1; active 1 PPS pulse -> 0.
    // Synchronize raw PPS_IN_EXT into ref_pll_clk first (INITIAL_VAL = 1 matches idle
    // U4 output so reset release creates no spurious rising edge and no combinational
    // logic sits ahead of the first ASYNC_REG flop), then invert to recover active-high
    // external PPS.
    wire pps_in_ext_sync;
    synchronizer #(.WIDTH(1), .STAGES(2), .INITIAL_VAL(1'b1)) u_sync_pps_ext (
        .clk (ref_pll_clk),
        .rst (ref_pll_rst),
        .in  (PPS_IN_EXT),
        .out (pps_in_ext_sync)
    );
    wire pps_ext = ~pps_in_ext_sync;

    // Discipline VCTCXO from synchronized 10 MHz when present, else external 1 PPS.
    // Stock UHD B210 sets ref_sel = 0 for both "internal" and "external" clock
    // sources, so keep REF_CLK_REQ = 1 and let clk10m_present + b205_ref_pll's
    // +/-50 ppm validator detect/reject external references automatically.
    wire ext_ref = clk10m_present ? clk10m_sync[1] : pps_ext;

    assign REF_CLK_REQ = 1'b1;

    b205_ref_pll u_b205_ref_pll (
        .reset   (ref_pll_rst),
        .clk     (ref_pll_clk),      // 200 MHz sample clock
        .refclk  (int_40mhz),        // 40 MHz VCTCXO clock
        .ref     (ext_ref),          // 10 MHz or 1 PPS external reference
        .lpps    (lpps),
        .is10meg (is10meg),
        .locked  (ext_ref_locked),
        .sclk    (CLK_40M_DAC_SCLK),
        .mosi    (CLK_40M_DAC_DIN),
        .sync_n  (CLK_40M_DAC_nSYNC)
    );

    // Transfer 200 MHz ref_pll_clk PPS signals synchronously into 100 MHz bus_clk
    // (same gen_clks MMCM, Clean/Timed 5 ns relationship). Because RF1 is a single
    // shared MMCX jack feeding both U4 (PPS_IN_EXT) and U5 (CLKIN_10MHz), a >=2.8 Vpp
    // 10 MHz clock also toggles U4 at 10 MHz: route b205_ref_pll's clean 10 MHz-
    // disciplined 1 Hz lpps whenever validated 10 MHz occupies RF1 (is10meg == 1),
    // and blank raw pps_ext while clk10m_present is validating so 10 MHz never floods
    // timekeeper_legacy or PPS_LED_inv.
    reg pps_ext_rf1_bus;
    always @(posedge bus_clk) begin
        if (bus_rst)
            pps_ext_rf1_bus <= 1'b0;
        else if (is10meg)
            pps_ext_rf1_bus <= lpps;
        else if (clk10m_present)
            pps_ext_rf1_bus <= 1'b0;
        else
            pps_ext_rf1_bus <= pps_ext;
    end

    // Honor UHD's pps_select (SR_CORE_SYNC[1:0]) in bus_clk and register once
    // for glitch-free distribution to b200_core and LED2 Green (PPS_LED_inv):
    //   2'b00 = gpsdo    (RF1: 10 MHz-disciplined lpps if is10meg, else pps_ext)
    //   2'b01 = external (RF1: 10 MHz-disciplined lpps if is10meg, else pps_ext)
    //   2'b10 = internal (100 MHz bus_clk pps_fpga_int)
    //   2'b11 = none     (0)
    reg pps_selected_r;
    always @(posedge bus_clk) begin
        if (bus_rst) begin
            pps_selected_r <= 1'b0;
        end else begin
            case (pps_select)
                2'b10:   pps_selected_r <= pps_fpga_int;
                2'b11:   pps_selected_r <= 1'b0;
                default: pps_selected_r <= pps_ext_rf1_bus;
            endcase
        end
    end

    ///////////////////////////////////////////////////////////////////////
    // Misc Control Registers (bus_clk domain)
    ///////////////////////////////////////////////////////////////////////
    wire [31:0] misc_outs;
    reg  [31:0] misc_outs_r;
    always @(posedge bus_clk) misc_outs_r <= misc_outs;

    wire swap_atr_n;
    wire codec_arst;
    wire mimo;
    wire ref_sel;
    wire tx_bandsel_a, tx_bandsel_b, rx_bandsel_a, rx_bandsel_b, rx_bandsel_c;

    assign { swap_atr_n, tx_bandsel_a, tx_bandsel_b, rx_bandsel_a, rx_bandsel_b,
             rx_bandsel_c, codec_arst, mimo, ref_sel } = misc_outs_r[8:0];

    ///////////////////////////////////////////////////////////////////////
    // AD936x I/O
    ///////////////////////////////////////////////////////////////////////
    // Registered reset source for libresdr_b205_io: re-initializes cat_clk
    // I/O state on both global reset/MMCM unlock and UHD codec_arst pulses
    // (even when CAT_DCLK_P stops during AD9361 hardware reset), driven by a
    // single FDPE flop to avoid combinational LUT glitches on PRE [LUTAR-1].
    reg cat_io_arst_r = 1'b1;
    always @(posedge bus_clk or negedge locked) begin
        if (!locked)
            cat_io_arst_r <= 1'b1;
        else
            cat_io_arst_r <= bus_rst | codec_arst;
    end

    wire [31:0] rx_data0, rx_data1;
    wire [31:0] tx_data0, tx_data1;
    wire        tx0_active, tx1_active;
    wire [7:0]  radio0_gpio, radio1_gpio;
    wire        radio0_pa_arm, radio1_pa_arm;

    libresdr_b205_io u_libresdr_b210_io (
        .areset      (cat_io_arst_r),
        .mimo        (mimo),
        .tx0_active  (tx0_active),
        .tx1_active  (tx1_active),
        .rx_clk      (CAT_DCLK_P),
        .rx_frame    (CAT_RX_FR_P),
        .rx_data     (CAT_P0_D),
        .rx_i0       (rx_data0[31:20]),
        .rx_q0       (rx_data0[15:4]),
        .rx_i1       (rx_data1[31:20]),
        .rx_q1       (rx_data1[15:4]),
        .radio_clk   (radio_clk),
        .tx_clk      (CAT_FBCLK_P),
        .tx_frame    (CAT_TX_FR_P),
        .tx_data     (CAT_P1_D),
        .tx_i0       (tx_data0[31:20]),
        .tx_q0       (tx_data0[15:4]),
        .tx_i1       (tx_data1[31:20]),
        .tx_q1       (tx_data1[15:4]),
        .rx_stb      (),
        .tx_stb      ()
    );
    assign {rx_data0[19:16], rx_data0[3:0], rx_data1[19:16], rx_data1[3:0]} = 16'h0;

    ///////////////////////////////////////////////////////////////////////
    // SPI connections
    ///////////////////////////////////////////////////////////////////////
    wire       mosi, miso, sclk;
    wire [7:0] sen;

    // AD936x Slave (slave 0)
    assign CAT_SPI_EN  =  sen[0];
    assign CAT_SPI_DI  = ~sen[0] & mosi;
    assign CAT_SPI_CLK = ~sen[0] & sclk;
    assign miso        = CAT_SPI_DO;

    ///////////////////////////////////////////////////////////////////////
    // Bus signals
    ///////////////////////////////////////////////////////////////////////
    wire [63:0] ctrl_tdata, resp_tdata, rx_tdata, tx_tdata;
    wire        ctrl_tlast, resp_tlast, rx_tlast, tx_tlast;
    wire        ctrl_tvalid, resp_tvalid, rx_tvalid, tx_tvalid;
    wire        ctrl_tready, resp_tready, rx_tready, tx_tready;

    ///////////////////////////////////////////////////////////////////////
    // Frontend ATR Assignments & Streamer-Armed TX PA Enable
    ///////////////////////////////////////////////////////////////////////
    wire swap_atr_n_r;
    synchronizer synchronizer_swap_atr_n (
        .clk(radio_clk), .rst(radio_rst), .in(swap_atr_n), .out(swap_atr_n_r)
    );

    // Pack frontend RF switch & RF port LED registers directly in OLOGIC IOBs.
    // Pre-invert bits [2:0] ahead of the flops so the active-low RF port LEDs
    // connect directly from OLOGIC Q to OBUF with no post-register inverter LUT
    // (initialized with bits [2:0] = 3'b111 so LEDs power up OFF).
    (* IOB = "TRUE" *) reg [6:0] fe0_gpio = 7'b000_0111;
    (* IOB = "TRUE" *) reg [6:0] fe1_gpio = 7'b000_0111;
    always @(posedge radio_clk) begin
        fe0_gpio <= (swap_atr_n_r ? radio1_gpio[6:0] : radio0_gpio[6:0]) ^ 7'b000_0111;
        fe1_gpio <= (swap_atr_n_r ? radio0_gpio[6:0] : radio1_gpio[6:0]) ^ 7'b000_0111;
    end

    // Register swap_atr_n-muxed PA arm signals in radio_clk before crossing
    // into bus_clk via dedicated 1-bit 2-FF synchronizers (zero comb before CDC).
    reg fe0_pa_arm_r = 1'b0;
    reg fe1_pa_arm_r = 1'b0;
    always @(posedge radio_clk) begin
        if (radio_rst) begin
            fe0_pa_arm_r <= 1'b0;
            fe1_pa_arm_r <= 1'b0;
        end else begin
            fe0_pa_arm_r <= swap_atr_n_r ? radio1_pa_arm : radio0_pa_arm;
            fe1_pa_arm_r <= swap_atr_n_r ? radio0_pa_arm : radio1_pa_arm;
        end
    end

    wire pa_arm1_bus, pa_arm2_bus;
    synchronizer #(.WIDTH(1), .STAGES(2), .INITIAL_VAL(1'b0)) synchronizer_pa_arm1 (
        .clk(bus_clk), .rst(bus_rst), .in(fe0_pa_arm_r), .out(pa_arm1_bus)
    );
    synchronizer #(.WIDTH(1), .STAGES(2), .INITIAL_VAL(1'b0)) synchronizer_pa_arm2 (
        .clk(bus_clk), .rst(bus_rst), .in(fe1_pa_arm_r), .out(pa_arm2_bus)
    );

    // Streamer-armed TX PA enable with 50 ms inrush stagger:
    // tx_enable1/tx_enable2 drive TPS22810DRVR slow load switches (U27/U24)
    // feeding +5V to the ADL5544ARKZ-R7 PAs. Keep both PAs OFF at boot, idle,
    // and RX-only/calibration; assert each channel once when UHD arms ATR bit 7
    // via get_tx_stream() and hold continuously HIGH across burst gaps and TDD
    // RX slots until the TX streamer closes. Enforce a 50 ms stagger between PA
    // turn-on events (CH1 priority if simultaneous; single-channel CH2 enables
    // immediately without waiting), while preserving UHD ATR per-burst control
    // of all SKY13351 RF switches and RF port LEDs.
    reg [22:0] pa_stagger_cnt = 23'd0;
    reg        tx_enable1_r   = 1'b0;
    reg        tx_enable2_r   = 1'b0;
    always @(posedge bus_clk) begin
        if (bus_rst) begin
            pa_stagger_cnt <= 23'd0;
            tx_enable1_r   <= 1'b0;
            tx_enable2_r   <= 1'b0;
        end else begin
            if (!pa_arm1_bus)
                tx_enable1_r <= 1'b0;
            if (!pa_arm2_bus)
                tx_enable2_r <= 1'b0;

            if (pa_stagger_cnt != 23'd0) begin
                pa_stagger_cnt <= pa_stagger_cnt - 23'd1;
            end else if (pa_arm1_bus && !tx_enable1_r) begin
                tx_enable1_r   <= 1'b1;
                pa_stagger_cnt <= (PA_STAGGER_CYCLES > 23'd0) ? (PA_STAGGER_CYCLES - 23'd1) : 23'd0;
            end else if (pa_arm2_bus && !tx_enable2_r) begin
                tx_enable2_r   <= 1'b1;
                pa_stagger_cnt <= (PA_STAGGER_CYCLES > 23'd0) ? (PA_STAGGER_CYCLES - 23'd1) : 23'd0;
            end
        end
    end

    assign tx_enable1 = tx_enable1_r;
    assign tx_enable2 = tx_enable2_r;
    assign {SFDX1_RX, SFDX1_TX, SRX1_RX, SRX1_TX, LED_RX1_inv, LED_TXRX1_RX_inv, LED_TXRX1_TX_inv} = fe0_gpio;
    assign {SFDX2_RX, SFDX2_TX, SRX2_RX, SRX2_TX, LED_RX2_inv, LED_TXRX2_RX_inv, LED_TXRX2_TX_inv} = fe1_gpio;

    // AD936x static control pins (SPI-controlled ENSM/AGC mode, matching Ettus B210)
    assign CAT_CTL_IN = 4'b0001;
    assign CAT_EN_AGC = 1'b1;
    assign CAT_TXnRX  = 1'b1;
    assign CAT_EN     = 1'b1;
    assign CAT_RESETn = ~codec_arst; // Active-low RESETB
    assign CAT_SYNC   = 1'b0;

    ///////////////////////////////////////////////////////////////////////
    // B200 Core
    ///////////////////////////////////////////////////////////////////////
    wire [9:0] fp_gpio_in, fp_gpio_out, fp_gpio_ddr;

    b200_core #(.EXTRA_BUFF_SIZE(12)) b200_core (
        .bus_clk(bus_clk), .bus_rst(bus_rst),
        .tx_tdata(tx_tdata), .tx_tlast(tx_tlast), .tx_tvalid(tx_tvalid), .tx_tready(tx_tready),
        .rx_tdata(rx_tdata), .rx_tlast(rx_tlast), .rx_tvalid(rx_tvalid), .rx_tready(rx_tready),
        .ctrl_tdata(ctrl_tdata), .ctrl_tlast(ctrl_tlast), .ctrl_tvalid(ctrl_tvalid), .ctrl_tready(ctrl_tready),
        .resp_tdata(resp_tdata), .resp_tlast(resp_tlast), .resp_tvalid(resp_tvalid), .resp_tready(resp_tready),

        .radio_clk(radio_clk), .radio_rst(radio_rst),
        .rx0(rx_data0), .rx1(rx_data1),
        .tx0(tx_data0), .tx1(tx_data1),
        .tx0_active(tx0_active), .tx1_active(tx1_active),
        .fe0_gpio_out(radio0_gpio), .fe1_gpio_out(radio1_gpio),
        .fe0_pa_arm(radio0_pa_arm), .fe1_pa_arm(radio1_pa_arm),
        .fp_gpio_in(fp_gpio_in), .fp_gpio_out(fp_gpio_out), .fp_gpio_ddr(fp_gpio_ddr),
        .rxd(1'b1), .txd(),

        .pps_ref(pps_selected_r),
        .pps_fpga_int(pps_fpga_int),
        .pps_select(pps_select),

        .sclk(sclk), .sen(sen), .mosi(mosi), .miso(miso),
        .rb_misc({31'b0, ext_ref_locked}), .misc_outs(misc_outs),

        .debug_scl(GPIF_CTL8), .debug_sda(GPIF_CTL6),
`ifdef DEBUG_UART
        .debug_txd(FPGA_TXD0), .debug_rxd(FPGA_RXD0),
`else
        .debug_txd(), .debug_rxd(1'b1),
`endif
        .lock_signals(CAT_CTL_OUT[7:6]),
        .debug()
    );

`ifdef TARGET_B210
    `ifdef DEBUG_UART
        gpio_atr_io #(.WIDTH(8)) gpio_atr_io_inst (
            .clk(radio_clk), .gpio_pins(fp_gpio),
            .gpio_ddr(fp_gpio_ddr[7:0]), .gpio_out(fp_gpio_out[7:0]), .gpio_in(fp_gpio_in[7:0])
        );
        assign fp_gpio_in[9:8] = 2'b00;
    `else
        gpio_atr_io #(.WIDTH(10)) gpio_atr_io_inst (
            .clk(radio_clk), .gpio_pins({FPGA_RXD0, FPGA_TXD0, fp_gpio}),
            .gpio_ddr(fp_gpio_ddr), .gpio_out(fp_gpio_out), .gpio_in(fp_gpio_in)
        );
    `endif
`else
    `ifdef DEBUG_UART
        assign fp_gpio_in = 10'h000;
    `else
        gpio_atr_io #(.WIDTH(2)) gpio_atr_io_inst (
            .clk(radio_clk), .gpio_pins({FPGA_RXD0, FPGA_TXD0}),
            .gpio_ddr(fp_gpio_ddr[9:8]), .gpio_out(fp_gpio_out[9:8]), .gpio_in(fp_gpio_in[9:8])
        );
        assign fp_gpio_in[7:0] = 8'h00;
    `endif
`endif

    ///////////////////////////////////////////////////////////////////////
    // GPIF2 (FX3 Slave FIFO32)
    ///////////////////////////////////////////////////////////////////////
    gpif2_slave_fifo32 #(.DATA_RX_FIFO_SIZE(14), .DATA_TX_FIFO_SIZE(14)) slave_fifo32 (
        .gpif_clk(gpif_clk), .gpif_rst(gpif_rst), .gpif_enb(1'b1),
        .gpif_ctl({GPIF_CTL8, GPIF_CTL6, GPIF_CTL5, GPIF_CTL4}), .fifoadr({GPIF_CTL11, GPIF_CTL12}),
        .slwr(GPIF_CTL1), .sloe(GPIF_CTL2), .slcs(GPIF_CTL0), .slrd(GPIF_CTL3), .pktend(GPIF_CTL7),
        .gpif_d(GPIF_D),

        .fifo_clk(bus_clk), .fifo_rst(bus_rst),
        .tx_tdata(tx_tdata), .tx_tlast(tx_tlast), .tx_tvalid(tx_tvalid), .tx_tready(tx_tready),
        .rx_tdata(rx_tdata), .rx_tlast(rx_tlast), .rx_tvalid(rx_tvalid), .rx_tready(rx_tready),
        .ctrl_tdata(ctrl_tdata), .ctrl_tlast(ctrl_tlast), .ctrl_tvalid(ctrl_tvalid), .ctrl_tready(ctrl_tready),
        .resp_tdata(resp_tdata), .resp_tlast(resp_tlast), .resp_tvalid(resp_tvalid), .resp_tready(resp_tready),

        .debug()
    );

    // Forward phase-deskewed 100 MHz IFCLK (gen_clks CLKOUT4, 288.0 deg = -2.000 ns)
    // to the FX3 PCLK pin, centering XC7A200T-2 ODDR+OBUF insertion delay across PVT.
    ODDR #(
        .DDR_CLK_EDGE("OPPOSITE_EDGE"),
        .INIT(1'b0),
        .SRTYPE("SYNC")
    ) ODDR_inst (
        .Q  (IFCLK),
        .C  (gpif_ifclk),
        .CE (1'b1),
        .D1 (1'b1),
        .D2 (1'b0),
        .R  (1'b0),
        .S  (1'b0)
    );

    ///////////////////////////////////////////////////////////////////////
    // Status & RF Port LEDs (all active-low on board)
    ///////////////////////////////////////////////////////////////////////
    assign PPS_LED_inv           = ~pps_selected_r;   // LED2 Green (W10): active PPS pulse (OFF when idle)
    assign REF_LOCKED_inv        = ~ext_ref_locked;   // LED1 Blue  (AB17, EXTCLK-LOCK): external ref lock
    assign REF_IS_10M_detect_inv = ~is10meg;          // LED2 Red   (W11): validated 10 MHz ref present
    assign LED_USER_B            = ~ext_ref_locked;   // LED2 Blue  (V10, USER_LED_B): external ref lock

    assign LED_RX1_R             = 1'b1;
    assign LED_RX1_B             = 1'b1;
    assign LED_RX2_R             = 1'b1;
    assign LED_RX2_B             = 1'b1;
    assign LED_TXRX1_B           = 1'b1;
    assign LED_TXRX2_B           = 1'b1;

endmodule
`default_nettype wire
