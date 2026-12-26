`timescale 1ns / 1ps                              // Time unit: 1 ns, precision: 1 ps

module tb_uart_tx;                                  // Testbench wrapper for uart_tx
    localparam int CLK_PERIOD = 10;                 // 10 ns clock period (100 MHz)
    localparam int TICK_DIV   = 4;                  // Divider ratio for simulated baud ticks

    logic clk = 0, rst = 1, tick = 0, start = 0, tx, busy; // Control, handshake, and serial signals
    logic [7:0] data = 8'h00;                       // Parallel byte bus driven into DUT
    int tick_cnt = 0;                               // Clock counter for tick generation

    uart_tx dut (.*);                               // Instantiate DUT with implicit port matching

    always #(CLK_PERIOD / 2) clk = ~clk;            // Free-running clock toggle every 5 ns

    always_ff @(posedge clk) begin                  // Generate periodic single-cycle tick pulses
        if (rst) begin                              // Reset counter and tick during reset
            tick_cnt <= 0;                          // Clear divider counter
            tick     <= 1'b0;                       // Deassert tick
        end else if (tick_cnt == TICK_DIV - 1) begin// Check if divider reached target count
            tick_cnt <= 0;                          // Wrap counter back to zero
            tick     <= 1'b1;                       // Pulse tick high for one cycle
        end else begin                              // Otherwise keep counting
            tick_cnt <= tick_cnt + 1;               // Increment counter
            tick     <= 1'b0;                       // Keep tick low
        end                                         // End divider branches
    end                                             // End tick generator

    task automatic send_and_check(input logic [7:0] byte_in, input logic [7:0] noise); // Send one byte and verify 8N1
        logic [7:0] captured;                       // Reconstructed byte sampled from tx
        @(posedge clk);                             // Align to rising clock edge
        wait (busy == 1'b0);                        // Wait until DUT is idle

        @(posedge clk);                             // Step to next rising edge
        data  <= byte_in;                           // Load byte to transmit
        start <= 1'b1;                              // Assert start pulse

        @(posedge clk);                             // Let DUT sample start on rising edge
        start <= 1'b0;                              // Return start to low
        #1;                                         // Step past NBA region so busy settles
        assert (busy == 1'b1) else $fatal(1, "busy did not assert after start"); // Check busy handshake

        @(posedge clk);                             // Advance one clock into active frame
        data  <= noise;                             // Drive noise onto data bus
        start <= 1'b1;                              // Assert bogus start while busy
        @(posedge clk);                             // Wait one clock edge
        start <= 1'b0;                              // Clear bogus start

        do @(posedge clk); while (!(tick && tx == 1'b0)); // Wait for start-bit tick edge

        for (int i = 0; i < 8; i++) begin           // Capture 8 data bits LSB-first
            do @(posedge clk); while (!tick);        // Wait for next bit tick
            captured[i] = tx;                       // Record bit i from serial line
        end                                         // End bit capture loop

        do @(posedge clk); while (!tick);            // Wait for stop-bit tick
        assert (tx == 1'b1) else $fatal(1, "Bad stop bit for 0x%0h", byte_in); // Verify stop bit is high
        assert (captured == byte_in) else $fatal(1, "Mismatch: exp 0x%0h got 0x%0h", byte_in, captured); // Check byte match
        $display("[PASS] 0x%0h (ignored 0x%0h)", byte_in, noise); // Log passing test
    endtask                                         // End send_and_check task

    initial begin                                   // Main test sequence
        repeat (3) @(posedge clk);                  // Hold reset for 3 clock edges
        rst = 1'b0;                                 // Deassert reset
        @(posedge clk);                             // Advance one clock after reset release
        #1;                                         // Let post-reset NBA updates settle
        assert (tx == 1'b1 && busy == 1'b0) else $fatal(1, "Bad reset state"); // Verify idle state

        send_and_check(8'hA5, 8'hFF);               // Test 0xA5 with 0xFF mid-frame noise
        send_and_check(8'h3C, 8'h00);               // Test 0x3C with 0x00 mid-frame noise

        $display("ALL UART_TX TESTS PASSED");       // Print final pass message
        $finish;                                    // End simulation
    end                                             // End initial block
endmodule                                           // End tb_uart_tx module