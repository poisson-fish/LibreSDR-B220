# LibreSDR B220 Mini — Patched UHD FPGA Gateware

Patched Xilinx Vivado FPGA gateware for the **LibreSDR B220 Mini** (`XC7A200T-2FBG484` + `AD9361`, UHD B210-compatible), maintained as a continued fork of [`bkerler/LibreSDR_UHD_B220_Mini_FPGA`](https://github.com/bkerler/LibreSDR_UHD_B220_Mini_FPGA).

> **Bitstream status:** All RTL, constraint, and Vivado project fixes are committed in `src/`. The prebuilt `usrp_b210_fpga.bin` in this repository remains the upstream baseline until a fresh release bitstream is compiled with Vivado 2025.1 and uploaded.

## What This Fixes

- **TX burst turn-on lag (110–700 ms "dead TX" window):** The stock bitstream gated `tx_enable1` and `tx_enable2` per burst via UHD ATR, which power-cycled the slow `TPS22810DRVR` load switches (`U27`/`U24`) feeding `+5V` to the `ADL5544` TX PAs on every transmission. Both PA rails are now kept continuously powered once FPGA clocks lock (with a 50 ms stagger on CH2 to limit USB inrush), while UHD ATR keeps full per-burst control of all `SKY13351` RF switches and RF port LEDs.
- **2×2 MIMO clocking, phase coherence, and timing closure:** Replaces the unsynchronized `BUFR`/`BUFGMUX` clock divider and its blanket `set_false_path` with parallel skew-matched `BUFG` (`cat_clk`) and `BUFGCE` (`radio_clk`) buffers directly from `CAT_DCLK_P` (`J20`, P-side SRCC). MIMO RX now double-buffers CH1 and commits `(RX0, RX1)` on the same clock edge (eliminating the random 50/50 1-sample inter-channel skew), MIMO TX locks deterministically to `radio_clk_ce`, and cross-domain `CAT_DCLK_P ↔ bus_clk` paths use bounded `set_max_delay -datapath_only 8.000`.
- **SISO TX zero-sample channel swap:** Replaces the stock `{tx_i0, tx_q0} != 0` mux heuristic with hardware TX-active ATR strobes (`radio0_gpio[7]` / `radio1_gpio[7]`) so transmitting a zero I/Q sample on CH0 never switches the AD9361 TX bus to idle CH1.
- **Simultaneous external 10 MHz + 1 PPS sync:** Honors UHD's `pps_select` (`external`, `internal`, `none`) independently of 10 MHz presence so dual-SDR setups using both an external 10 MHz reference and external 1 PPS work simultaneously. Removes the resetless `clk_wiz_0` MMCM (which sat at Artix-7's 10 MHz minimum input floor and injected jitter) in favor of a digital 10 MHz presence detector in the 200 MHz `ref_pll_clk` domain.
- **VCTCXO disciplining (`b205_ref_pll` / `DAC5311`):** Stops continuous ~12.5 MHz SPI traffic next to the 40 MHz VCTCXO by writing the 8-bit `DAC5311` once after reset and only when active DAC bits change. Adds a 10 ms (±50 ppm) 10 MHz frequency validator, fixes a 1-cycle stale-error bug in the 1-PPS loop gain path, and cleanly initializes all registers on reset.
- **AD9361 SPI write gating & `b200_core` fixes:** Scopes the `REG_INPUT_SELECT` (`0x004`) wideband-A balun override strictly to single-byte writes on AD9361 slave 0, fixes the `sr_misc` reset value (`32'h0`), and fixes `r1_tx_tready` backpressure in single-radio builds.
- **EEPROM safety, status LEDs, and repo hygiene:** Removes the unused `encpy`/EEPROM block (which attempted invalid 1-byte I2C writes to the 2-byte `24AA128T` EEPROM on boot) and tri-states `scl`/`sda`. Fixes status LED polarity and naming (`REF_LOCKED_inv`, `LED_USER_B` on `V10`, `PPS_LED_inv`, `REF_IS_10M_detect_inv`), ties unused UART RX inputs idle-high, and drops the stale 32 MB `.dcp` checkpoint and debug logs.

## Building with Vivado (Windows or Linux)

Tested target toolchain: **Vivado 2025.1** (Part `xc7a200tfbg484-2`).

> **Windows tip:** Clone to a short path (for example `C:\src\LibreSDR-B220`) to stay well under Windows' 260-character path limit during IP generation.

### Option A — Batch CLI Build (Recommended)

From the repository root:

```powershell
# Windows PowerShell (adjust Vivado path / CPU job count as needed)
& "C:\Xilinx\Vivado\2025.1\bin\vivado.bat" -mode batch -source scripts\build_fpga.tcl -tclargs 8
```

```bash
# Linux or Vivado Tcl Shell
vivado -mode batch -source scripts/build_fpga.tcl -tclargs 8
```

The script synthesizes, implements, checks post-route WNS/WHS timing slack, writes reports to `build/timing_summary.rpt` and `build/utilization.rpt`, and copies the finished bitstream to `usrp_b210_fpga.bin` at the repository root.

### Option B — Vivado GUI

1. Open `src/libresdr_b210.xpr` in Vivado.
2. Click **Generate Bitstream** (`BIN` output is pre-enabled in `impl_1`).
3. Verify `WNS >= 0` and `WHS >= 0` in the post-route Timing Summary.
4. Copy `src/libresdr_b210.runs/impl_1/libresdr_b210.bin` to `usrp_b210_fpga.bin`.

## Deploying with UHD

Point UHD to the compiled bitstream in `~/.config/uhd.conf` (or `/etc/uhd/uhd.conf`), using your unit's serial from `uhd_find_devices`:

```ini
[type=b200]
fpga=/path/to/LibreSDR-B220/usrp_b210_fpga.bin
```

Or match per-device using `[serial=<YOUR_SERIAL>]`.

> **RF Safety:** Never cable TX directly to RX (or cable two B220 Mini units together) without **at least 30 dB** of inline attenuation — the `ADL5544` TX stage can exceed +15 dBm while the `AD9361` RX absolute maximum input is +2.5 dBm.

## Hardware Reference

Full board schematic: [`schematics/miniRev0.pdf`](schematics/miniRev0.pdf).

![Board](pics/board.jpg)
![Specs](pics/specs.webp)
![Schematic](pics/wiring.webp)
