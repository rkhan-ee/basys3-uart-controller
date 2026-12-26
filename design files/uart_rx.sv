`timescale 1ns / 1ps

module uart_rx #( // 16x oversampling UART receiver
    parameter int CLK_FREQ = 100_000_000, BAUD_RATE = 115_200, OSR = 16
)(
    input  logic       clk, rst, rx, // Async rx idles high
    output logic [7:0] data, // Received byte (LSB-first)
    output logic       done  // Pulses high for 1 os_tick when valid
);
    localparam int OS_DIV = CLK_FREQ / (BAUD_RATE * OSR); // Clocks per oversample tick
    typedef enum logic [1:0] {IDLE, START, DATA, STOP} state_t;

    state_t state;
    logic [$clog2(OS_DIV)-1:0] div_cnt;
    logic [$clog2(OSR)-1:0]    os_cnt;    // Tick counter within current bit
    logic [2:0]                bit_idx;   // Data bit index (0..7)
    logic [7:0]                shift_reg;
    logic                      rx_ff1, rx_ff2, os_tick; // 2-FF sync + 16x strobe

    always_ff @(posedge clk) begin
        if (rst) begin
            {rx_ff1, rx_ff2} <= 2'b11;
            {div_cnt, os_cnt, bit_idx, shift_reg, data} <= '0;
            {os_tick, done} <= 2'b00;
            state <= IDLE;
        end else begin
            {rx_ff1, rx_ff2} <= {rx, rx_ff1}; // Metastability synchronizer
            done <= 1'b0;
            os_tick <= (div_cnt == OS_DIV - 1);
            div_cnt <= (div_cnt == OS_DIV - 1) ? '0 : div_cnt + 1'b1;

            if (os_tick) case (state)
                IDLE:  begin os_cnt <= '0; if (!rx_ff2) state <= START; end // Wait for start bit
                START: if (os_cnt == OSR/2 - 1) begin // Verify start bit at mid-bit
                           os_cnt <= '0; bit_idx <= 0;
                           state <= rx_ff2 ? IDLE : DATA;
                       end else os_cnt <= os_cnt + 1'b1;
                DATA:  if (os_cnt == OSR - 1) begin // Sample 8 bits LSB-first
                           os_cnt <= '0; shift_reg[bit_idx] <= rx_ff2;
                           if (bit_idx == 7) state <= STOP; else bit_idx <= bit_idx + 1'b1;
                       end else os_cnt <= os_cnt + 1'b1;
                STOP:  if (os_cnt == OSR - 1) begin // Check stop bit, then latch byte
                           os_cnt <= '0;
                           if (rx_ff2) begin data <= shift_reg; done <= 1'b1; end
                           state <= IDLE;
                       end else os_cnt <= os_cnt + 1'b1;
            endcase
        end
    end
endmodule