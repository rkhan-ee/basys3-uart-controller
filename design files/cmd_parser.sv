`timescale 1ns / 1ps

module cmd_parser #(
    parameter string GREETING = "HELLO\r\n"
) (
    input  logic       clk,
    input  logic       rst,        // Synchronous active-high reset
    input  logic       fifo_empty,
    input  logic [7:0] fifo_dout,
    output logic       fifo_rd_en,
    output logic       led,
    input  logic       tx_busy,
    output logic       tx_start,   // 1-cycle strobe to send tx_data
    output logic [7:0] tx_data
);
    localparam int MSG_LEN = 7;
    localparam logic [7:0] GREETING_BYTES [0:MSG_LEN-1] = '{
        8'h48, // 'H'
        8'h45, // 'E'
        8'h4C, // 'L'
        8'h4C, // 'L'
        8'h4F, // 'O'
        8'h0D, // '\r'
        8'h0A  // '\n'
    };

    typedef enum logic [2:0] {
        S_IDLE,
        S_POP,
        S_DECODE,
        S_SEND_WAIT,
        S_SEND_PULSE
    } state_t;

    state_t     state;
    logic [7:0] cmd_byte;
    int         msg_idx;
    logic       saw_busy;

    always_ff @(posedge clk) begin
        if (rst) begin
            state      <= S_IDLE;
            fifo_rd_en <= 1'b0;
            led        <= 1'b0;
            tx_start   <= 1'b0;
            tx_data    <= 8'h00;
            msg_idx    <= 0;
            cmd_byte   <= 8'h00;
            saw_busy   <= 1'b0;
        end else begin
            // Default 1-cycle strobes
            fifo_rd_en <= 1'b0;
            tx_start   <= 1'b0;

            case (state)
                S_IDLE: begin
                    saw_busy <= 1'b0;
                    if (!fifo_empty) begin
                        cmd_byte   <= fifo_dout; // Capture fall-through byte
                        fifo_rd_en <= 1'b1;      // Pop it from rx_fifo
                        state      <= S_POP;
                    end
                end

                S_POP: begin
                    // Wait 1 cycle so rx_fifo pointers/empty update cleanly
                    state <= S_DECODE;
                end

                S_DECODE: begin
                    if ((cmd_byte == 8'h4C) || (cmd_byte == 8'h6C)) begin // 'L' or 'l'
                        led   <= ~led;
                        state <= S_IDLE;
                    end else begin
                        msg_idx  <= 0;
                        saw_busy <= 1'b0;
                        state    <= S_SEND_WAIT;
                    end
                end

                S_SEND_WAIT: begin
                    if (!tx_busy) begin
                        tx_data  <= GREETING_BYTES[msg_idx];
                        tx_start <= 1'b1;
                        saw_busy <= 1'b0;
                        state    <= S_SEND_PULSE;
                    end
                end

                S_SEND_PULSE: begin
                    if (tx_busy) begin
                        saw_busy <= 1'b1;
                    end else if (saw_busy) begin
                        if (msg_idx + 1 < MSG_LEN) begin
                            msg_idx  <= msg_idx + 1;
                            saw_busy <= 1'b0;
                            state    <= S_SEND_WAIT;
                        end else begin
                            saw_busy <= 1'b0;
                            state    <= S_IDLE;
                        end
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end
endmodule