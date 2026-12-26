`timescale 1ns / 1ps

module baud_gen_tb;
    localparam int BASYS_CLK_FREQ = 100000000;            // pretend clock speed is 100000000
    localparam int BAUD_RATE = 115200;             // pretend baud rate is 115200, so the design counts 100000000/115200 = 868 clocks per bit

    logic rst;                                      // reset signal; the testbench drives it (1 = reset on, 0 = reset off)
    logic clk;                                      // clock signal; the testbench drives it (the design waits on this)
    logic tick;                                     // the design's output pulse; the testbench only watches it

    // plug in the design
    baud_gen #(                                     // make one copy of baud_gen, and the # section sets its settings
        .BASYS_CLK_FREQ(BASYS_CLK_FREQ),            // set the design's clock setting to the testbench's value (100000000)
        .BAUD_RATE(BAUD_RATE)                       // set the design's baud rate setting to the testbench's value (115200)
    ) dut (                                         // name this copy "dut" (device under test), then list its connections
        .clk(clk),                                  // connect the design's clk port to the testbench's clk signal
        .rst(rst),                                  // connect the design's rst port to the testbench's rst signal
        .tick(tick)                                 // connect the design's tick port to the testbench's tick signal
    );                                              // end of the connection list

    // clock: start at 0, flip every 5 ns
    initial clk = 1'b0;                             // at time 0, set the clock to 0 so it starts from a known value instead of X
    always #5 clk = ~clk;                           // every 5 ns, flip the clock (0 to 1, 1 to 0); a full cycle takes 10 ns, which is a 100 MHz clock

    initial begin                                   // start of the test sequence; this block runs once, from time 0
        rst = 1'b1;                                 // start in reset, so count and tick get forced to 0 on the first clock edges
        #500;                                        // wait 20 ns (2 clock cycles) while reset is held on
        rst = 1'b0;                                 // release reset, so the counter starts counting
        #20000;                                       // let it run for 500 ns (50 clocks), long enough to see several ticks
        $finish;                                    // stop the simulation
    end                                             // end of the test sequence

endmodule        
