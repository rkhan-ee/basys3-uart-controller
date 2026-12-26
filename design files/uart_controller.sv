`timescale 1ns / 1ps

module uart_controller #(
    parameter int    CLK_FREQ_HZ  = 100_000_000,
    parameter int    BAUD_RATE    = 115_200,
    parameter int    OSR          = 16,
    parameter int    FIFO_DEPTH   = 8,
    parameter string GREETING     = "HELLO\r\n"
) (
    input  logic       clk,
    input  logic       rst,          // Synchronous active-high reset
    input  logic       rx,           // Serial input line
    output logic       tx,           // Serial output line
    output logic       led,          // Toggles on 'L' or 'l'
    output logic       tx_busy,      // Exposed for testbench/status visibility
    output logic       fifo_full,
    output logic       fifo_empty,
    output logic       fifo_overflow,
    output logic       fifo_underflow
);
    logic       tx_tick;

    logic [7:0] rx_data;
    logic       rx_done;
    logic       rx_done_d;
    logic       rx_done_pulse;

    logic [7:0] fifo_dout;
    logic       fifo_rd_en;

    logic       tx_start;
    logic [7:0] tx_data;

    baud_gen #(
        .BASYS_CLK_FREQ(CLK_FREQ_HZ),
        .BAUD_RATE     (BAUD_RATE)
    ) u_baud_gen (
        .clk  (clk),
        .rst  (rst),
        .tick (tx_tick)
    );

    uart_rx #(
        .CLK_FREQ (CLK_FREQ_HZ),
        .BAUD_RATE(BAUD_RATE),
        .OSR      (OSR)
    ) u_uart_rx (
        .clk  (clk),
        .rst  (rst),
        .rx   (rx),
        .data (rx_data),
        .done (rx_done)
    );

    // Convert rx_done (which lasts 1 os_tick) into a single clk-cycle write pulse
    always_ff @(posedge clk) begin
        if (rst) begin
            rx_done_d <= 1'b0;
        end else begin
            rx_done_d <= rx_done;
        end
    end
    assign rx_done_pulse = rx_done && !rx_done_d;

    rx_fifo #(
        .DATA_WIDTH(8),
        .DEPTH     (FIFO_DEPTH)
    ) u_rx_fifo (
        .clk       (clk),
        .rst       (rst),
        .wr_en     (rx_done_pulse),
        .din       (rx_data),
        .rd_en     (fifo_rd_en),
        .dout      (fifo_dout),
        .full      (fifo_full),
        .empty     (fifo_empty),
        .overflow  (fifo_overflow),
        .underflow (fifo_underflow)
    );

    cmd_parser #(
        .GREETING(GREETING)
    ) u_cmd_parser (
        .clk        (clk),
        .rst        (rst),
        .fifo_empty (fifo_empty),
        .fifo_dout  (fifo_dout),
        .fifo_rd_en (fifo_rd_en),
        .led        (led),
        .tx_busy    (tx_busy),
        .tx_start   (tx_start),
        .tx_data    (tx_data)
    );

    uart_tx u_uart_tx (
        .clk   (clk),
        .rst   (rst),
        .tick  (tx_tick),
        .start (tx_start),
        .data  (tx_data),
        .tx    (tx),
        .busy  (tx_busy)
    );
endmodule