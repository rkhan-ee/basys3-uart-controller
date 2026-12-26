# Basys 3 UART Controller (SystemVerilog)

A hardware-verified **SystemVerilog UART controller** implemented on the **Digilent Basys 3 FPGA (Artix-7 `xc7a35t`)**. Operating at **100 MHz** and **115,200 baud (8N1)**, the design pairs a baud-rate generator, 16x oversampling receiver, transmitter, and 8-deep RX FIFO with a command parser that toggles `LD0` on `L`/`l` and responds with `HELLO\r\n` on other incoming bytes.

## Features

- **115,200 baud (8N1)** full-duplex UART communication over USB-UART (`COM` port)
- **16x oversampling RX** with an **8-deep first-word fall-through (FWFT) RX FIFO**
- **Interactive command parser:**
  - `L` / `l` — Immediately toggles `LD0`
  - Any other byte — Transmits `HELLO\r\n` back over UART
- **Status LEDs (`LD1`–`LD5`)** for live hardware visibility
- **Verified in simulation and on hardware** using Vivado and Tera Term

## Hardware & Pin Mapping (`basys3_uart.xdc`)

| Signal | Basys 3 Pin | Description |
| :--- | :--- | :--- |
| `clk` | `W5` | 100 MHz on-board clock |
| `rst` | `U18` | Center pushbutton (`BTNC`), synchronous active-high reset |
| `rx` | `B18` | USB-UART receive (host → FPGA) |
| `tx` | `A18` | USB-UART transmit (FPGA → host) |
| `led` | `U16` | `LD0` — toggled by `L` / `l` |
| Status LEDs | `LD1`–`LD5` | RX/TX/FIFO status indicators |

## Repository Structure

```text
basys3-uart-controller/
├── .gitattributes
├── README.md
├── constraints/
│   └── basys3_uart.xdc
├── design files/
│   ├── baud_gen.sv
│   ├── cmd_parser.sv
│   ├── rx_fifo.sv
│   ├── uart_controller.sv
│   ├── uart_rx.sv
│   └── uart_tx.sv
├── simulations/
│   ├── baud_gen_tb.sv
│   ├── tb_uart_controller.sv
│   ├── tb_uart_rx.sv
│   └── tb_uart_tx.sv
└── docs/
    ├── media/
    │   └── demo_uart.mp4
    └── sim/
        ├── Baud_gen_sim3.png
        ├── Uart_rx_sim.png
        ├── Uart_tx_sim.png
        └── uart_controller_sim.png
```

## Build & Run (Vivado + Tera Term)

1. **Create a Vivado project** targeting the Basys 3 (`xc7a35tcpg236-1`).
2. **Add sources:**
   - Add all `.sv` files from `design files/` as Design Sources.
   - Add all `.sv` files from `simulations/` as Simulation Sources.
   - Add `constraints/basys3_uart.xdc` as a Constraints file.
3. **Generate Bitstream:** Run Synthesis, Implementation, and Generate Bitstream.
4. **Program the FPGA:** Open Hardware Manager → Auto Connect → Program Device and load the generated `.bit` file.
5. **Connect via Tera Term:**
   - **Port:** Your Basys 3 USB-UART COM port (e.g., `COM3`)
   - **Baud rate:** `115200`
   - **Data:** 8 bit, **Parity:** none, **Stop bits:** 1 bit, **Flow control:** none
   - **Enable **Setup → Terminal → Local echo** to see typed keystrokes.
6. **Test:** Press and release `BTNC` to reset, tap `L` (or `l`) to toggle `LD0`, and press any other key (e.g., `a`) to receive `HELLO\r\n`.

## Verification

### Simulation Waveforms

- **Top-level controller** (`docs/sim/uart_controller_sim.png`): Behavioural simulation confirming `rx`, `tx`, `led` toggling, FIFO flags, and 0 errors (`PASS: tb_uart_controller completed with 0 errors`).
- **TX module** (`docs/sim/Uart_tx_sim.png`): Confirms frame timing, start/busy handshake, and testbench pass output (`ALL UART_TX TESTS PASSED`).
- **RX module** (`docs/sim/Uart_rx_sim.png`): Confirms start/stop framing and byte decoding (`a5`, `3c`).
- **Baud generator** (`docs/sim/Baud_gen_sim3.png`): Scaled testbench waveform confirming count wrap and periodic tick generation.

### Hardware Demo

- **Demo video** (`docs/media/demo_uart.mp4`): Live Basys 3 programming (`DONE` lit) and Tera Term (`COM3`) interaction.

## Hardware Debugging Highlights

Two key RTL fixes were required to move from simulation to stable multi-byte hardware operation:

- **TX handshake race (`tx_start` / `tx_busy`):** In `cmd_parser.sv`, multi-byte transmissions originally advanced before `uart_tx` asserted `tx_busy`. Adding a `saw_busy` tracking flag inside `S_SEND_PULSE` guarantees each byte completes cleanly before the next byte starts.
- **Synthesis-friendly string storage:** Replaced string indexing with an explicit constant byte array (`GREETING_BYTES`) for `"HELLO\r\n"` to ensure clean synthesis in Vivado.

> **Note:** In the current parser, carriage return (`\r`) and line feed (`\n`) sent by Enter are treated as standard non-`L` bytes and trigger an additional `HELLO\r\n` response.