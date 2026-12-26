`timescale 1ns / 1ps

module baud_gen #( // start of the baud rate generator block; the # section holds its settings
    parameter int BASYS_CLK_FREQ = 100000000, //frequency of basys board clock signals (100 MHz = 100 million ticks per second)
    parameter int BAUD_RATE = 115200 //obtained from ideal rates on the internet (bits per second the UART sends)
)( // end of settings, start of the list of wires going in and out
    input logic clk, //clock: the fast 100 MHz signal that everything inside waits on
    input logic rst, //reset: when 1, forces the counter and tick back to 0 so we start from a known state
    output logic tick //output ticks: pulses to 1 for one clock cycle every bit time, telling the UART "move to the next bit"
); // end of the port list

    localparam int CLKS_PER_BIT = BASYS_CLK_FREQ / BAUD_RATE; // constant 868 clocks per bit (100,000,000 / 115,200, decimals dropped)
    logic [$clog2(CLKS_PER_BIT)-1:0] count; //10 bit counter to cover 868 combinations for clk pulses/bit ($clog2 works out the width)
    
    always_ff @(posedge clk) begin // on every rising edge of the clock, run the code below (this describes flip-flops)
        if (rst) begin // if reset is pressed, this branch wins over everything else
            count <= '0; // clear the counter to 0 ('0 fills every bit with 0, whatever the width)
            tick  <= 1'b0; // make sure no tick is sent while in reset
        end else if (count == CLKS_PER_BIT - 1) begin // otherwise, if the counter reached 867 (0 to 867 is 868 counts)
            count <= '0; // wrap the counter back to 0 to start the next bit period
            tick  <= 1'b1; // raise tick to 1 for the next clock cycle: this is the pulse
        end else begin // otherwise, the normal case (867 out of every 868 clocks)
            count <= count +1; // add 1 to the counter, so it counts clock cycles
            tick  <= 1'b0;  // keep tick at 0 so the pulse lasts only one clock cycle
        end
   end
  
endmodule
