`timescale 1ns / 1ps

module tb_uart_controller;
    localparam int    CLK_FREQ_HZ   = 100_000_000;
    localparam int    BAUD_RATE     = 115_200;
    localparam real   BIT_PERIOD_NS = 1_000_000_000.0 / BAUD_RATE; // ~8680.55 ns
    localparam string GREETING      = "OK\n"; // Short greeting for fast XSim runtime

    logic clk = 1'b0;
    logic rst = 1'b1;
    logic rx  = 1'b1;

    logic tx;
    logic led;
    logic tx_busy;
    logic fifo_full;
    logic fifo_empty;
    logic fifo_overflow;
    logic fifo_underflow;

    int errors = 0;

    always #5 clk = ~clk; // 100 MHz

    uart_controller #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ),
        .BAUD_RATE  (BAUD_RATE),
        .OSR        (16),
        .FIFO_DEPTH (8),
        .GREETING   (GREETING)
    ) dut (
        .clk           (clk),
        .rst           (rst),
        .rx            (rx),
        .tx            (tx),
        .led           (led),
        .tx_busy       (tx_busy),
        .fifo_full     (fifo_full),
        .fifo_empty    (fifo_empty),
        .fifo_overflow (fifo_overflow),
        .fifo_underflow(fifo_underflow)
    );

    // Bit-bang one 8N1 byte into dut.rx
    task automatic send_uart_byte(input byte b, input bit bad_stop = 1'b0);
        int i;
        begin
            rx = 1'b0; // Start bit
            #(BIT_PERIOD_NS);
            for (i = 0; i < 8; i++) begin
                rx = b[i];
                #(BIT_PERIOD_NS);
            end
            rx = bad_stop ? 1'b0 : 1'b1; // Stop bit (0 = framing error)
            #(BIT_PERIOD_NS);
            rx = 1'b1; // Return to idle
            #(BIT_PERIOD_NS * 0.5);
        end
    endtask

    // Capture one 8N1 byte from dut.tx with a bounded timeout
    task automatic recv_uart_byte(output byte b, input real timeout_ns = 500_000.0);
        int i;
        realtime elapsed;
        begin
            elapsed = 0.0;
            while (tx === 1'b1 && elapsed < timeout_ns) begin
                #10;
                elapsed += 10.0;
            end
            if (tx !== 1'b0) begin
                $display("ERROR @ %0t: Timed out waiting for TX start bit", $time);
                errors++;
                b = 8'h00;
                return;
            end
            #(BIT_PERIOD_NS * 1.5); // Sample midpoint of bit 0
            for (i = 0; i < 8; i++) begin
                b[i] = tx;
                #(BIT_PERIOD_NS);
            end
            if (tx !== 1'b1) begin
                $display("ERROR @ %0t: TX stop bit not high (got %b)", $time, tx);
                errors++;
            end
        end
    endtask

    // Hard watchdog so Vivado XSim can never hang
    initial begin
        #4_000_000; // 4 ms cap
        $display("ERROR: Simulation watchdog hit");
        $fatal(1);
    end

    initial begin
        logic led_before;
        byte  rx_echo;
        int   k;

        // 1. Reset check
        repeat (10) @(posedge clk);
        rst = 1'b0;
        repeat (10) @(posedge clk);

        if (!fifo_empty) begin
            $display("ERROR: FIFO should be empty after reset");
            errors++;
        end

        // 2. Toggle LED with 'L' (no TX reply expected)
        led_before = led;
        send_uart_byte("L");
        repeat (2000) @(posedge clk);
        if (led === led_before) begin
            $display("ERROR: LED did not toggle on 'L'");
            errors++;
        end

        // 3. Send 'A' -> expect greeting "OK\n" on TX
        send_uart_byte("A");
        for (k = 0; k < GREETING.len(); k++) begin
            recv_uart_byte(rx_echo);
            if (rx_echo !== GREETING[k]) begin
                $display("ERROR: Greeting byte %0d mismatch: got %h expected %h", k, rx_echo, GREETING[k]);
                errors++;
            end
        end

        // 4. Framing error test (bad stop bit -> should drop byte, no TX start)
        send_uart_byte(8'h5A, 1'b1);
        repeat (2000) @(posedge clk);
        if (tx_busy) begin
            $display("ERROR: TX started after framing-error byte");
            errors++;
        end

        // 5. Back-to-back burst ('l' x4) to exercise RX -> FIFO -> parser flow
        for (k = 0; k < 4; k++) begin
            send_uart_byte("l");
        end
        repeat (8000) @(posedge clk);

        if (fifo_overflow) begin
            $display("ERROR: Unexpected FIFO overflow during 4-byte burst");
            errors++;
        end

        if (errors == 0)
            $display("PASS: tb_uart_controller completed with 0 errors");
        else
            $display("FAIL: tb_uart_controller completed with %0d errors", errors);

        $finish;
    end
endmodule