`timescale 1ns / 1ps                                

module uart_tx (                                    // start of the UART transmitter block
    input  logic       clk,     // clock: everything inside updates on its rising edge
    input  logic       rst,     // reset: forces the transmitter back to idle
    input  logic       tick,    // pulse from baud_gen: one per bit time (every 868 clocks)
    input  logic       start,   // pulse that says "send the byte now"
    input  logic [7:0] data,    // the byte to send
    output logic       tx,      // the single wire going out toward the PC
    output logic       busy     // 1 while a byte is being sent
);                                                  // end of the port list

    typedef enum logic [1:0] {                      // create named states; 2 bits can hold our 4 states
        IDLE,                                       // waiting for a byte to send; tx sits high
        START,                                      // byte accepted; waiting for the next tick to begin the start bit
        DATA,                                       // start bit and the 8 data bits are being sent
        STOP                                        // last data bit is on the wire; waiting for its tick to end, then send the stop bit
    } state_t;                                      // name of the new type

    state_t     state;                              // the variable that holds the current state
    logic [2:0] bit_index;                          // which data bit we're on (0 to 7)
    logic [7:0] data_reg;                           // our own copy of the byte, so it can't change while we're sending

    always_ff @(posedge clk) begin                  // on every rising clock edge, run the code below (registers)
        if (rst) begin                              // reset wins over everything else
            state     <= IDLE;                      // go back to the idle state
            tx        <= 1'b1;                      // the line sits high when idle
            busy      <= 1'b0;                      // not sending anything
            bit_index <= '0;                        // start the bit counter at 0
            data_reg  <= '0;                        // clear the stored byte
        end else begin                              // normal operation
            case (state)                            // do something different depending on the current state
                IDLE: begin                         // waiting for a byte
                    tx   <= 1'b1;                   // keep the line high (idle level)
                    busy <= 1'b0;                   // we are free to take a byte
                    if (start) begin                // the outside world says "send now"
                        data_reg <= data;           // grab a copy of the byte right now
                        busy     <= 1'b1;           // tell the outside world we're busy (this overrides the 0 above)
                        state    <= START;          // move on to wait for the next bit boundary
                    end                             // end of the start check
                end                                 // end of IDLE
                START: begin                        // wait for a tick so the start bit lasts a full bit time
                    if (tick) begin                 // a bit boundary just arrived
                        tx        <= 1'b0;          // pull the line low: this begins the start bit
                        bit_index <= '0;            // the next data bit to send is bit 0
                        state     <= DATA;          // move on to sending data
                    end                             // end of the tick check
                end                                 // end of START
                DATA: begin                         // the start bit is on the wire now; each tick puts out the next bit
                    if (tick) begin                 // one bit time has passed, so output the next bit
                        tx <= data_reg[bit_index];  // put the next data bit on the wire (least significant bit first)
                        if (bit_index == 3'd7) begin // that was the last data bit (bit 7)
                            bit_index <= '0;        // reset the counter for the next byte
                            state     <= STOP;      // go finish up
                        end else begin              // still more data bits to go
                            bit_index <= bit_index + 1; // move to the next data bit
                        end                         // end of the last-bit check
                    end                             // end of the tick check
                end                                 // end of DATA
                STOP: begin                         // bit 7 is on the wire; wait for its tick to end
                    if (tick) begin                 // bit 7 has had its full bit time
                        tx    <= 1'b1;              // put the line high: this begins the stop bit
                        busy  <= 1'b0;              // we can accept a new byte (its start bit waits for the next tick, so the stop bit still gets a full bit time)
                        state <= IDLE;              // go back to waiting
                    end                             // end of the tick check
                end                                 // end of STOP
                default: state <= IDLE;             // safety net: if the state is ever invalid, recover to idle
            endcase                                 // end of the case on state
        end                                         // end of the reset / normal split
    end                                             // end of the always_ff block

endmodule                                           // end of the uart_tx module