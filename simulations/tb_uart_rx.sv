`timescale 1ns / 1ps

module tb_uart_rx;
    localparam int CLK_FREQ     = 100_000_000;
    localparam int BAUD_RATE    = 115_200;
    localparam int BIT_NS       = 1_000_000_000 / BAUD_RATE; // ~8680 ns per bit
    localparam int FRAME_TIMEOUT = BIT_NS * 14;

    logic       clk = 1'b0;
    logic       rst = 1'b1;
    logic       rx  = 1'b1; // UART line idles high
    logic [7:0] data;
    logic       done;

    uart_rx #(
        .CLK_FREQ (CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) dut (
        .clk (clk),
        .rst (rst),
        .rx  (rx),
        .data(data),
        .done(done)
    );

    always #5 clk = ~clk; // 100 MHz clock

    task automatic send_byte(input logic [7:0] byte_val);
        rx = 1'b0; // Start bit
        #(BIT_NS);
        for (int i = 0; i < 8; i++) begin
            rx = byte_val[i]; // LSB first
            #(BIT_NS);
        end
        rx = 1'b1; // Stop bit
        #(BIT_NS);
    endtask

    task automatic send_and_check(input logic [7:0] expected_val);
        bit got_done;
        got_done = 1'b0;

        $display("t=%0t sending 0x%02h", $time, expected_val);

        fork
            begin : drive_frame
                send_byte(expected_val);
            end
            begin : wait_for_done
                @(posedge done);
                got_done = 1'b1;
                $display("t=%0t rx got 0x%02h (expected %02h)", $time, data, expected_val);
            end
            begin : frame_watchdog
                #(FRAME_TIMEOUT);
                if (!got_done) begin
                    $display("t=%0t TIMEOUT waiting for done on 0x%02h (last data=0x%02h)",
                             $time, expected_val, data);
                end
            end
        join_any
        disable fork;

        // Allow any trailing stop-bit settle time before the next frame
        #(BIT_NS);
    endtask

    initial begin
        repeat (5) @(posedge clk);
        rst = 1'b0;
        repeat (5) @(posedge clk);

        // 1. False start-bit glitch (should NOT set done)
        $display("t=%0t sending glitch", $time);
        rx = 1'b0;
        #(BIT_NS / 4);
        rx = 1'b1;
        #(BIT_NS * 2);

        // 2. Valid byte 0xA5
        send_and_check(8'hA5);

        // 3. Valid byte 0x3C
        send_and_check(8'h3C);

        // 4. Framing error (stop bit forced low -> should NOT set done)
        $display("t=%0t sending framing error", $time);
        rx = 1'b0;
        #(BIT_NS);
        for (int i = 0; i < 8; i++) begin
            rx = 1'b1;
            #(BIT_NS);
        end
        rx = 1'b0;
        #(BIT_NS * 2);
        rx = 1'b1;
        #(BIT_NS * 2);

        $display("t=%0t tb_uart_rx complete", $time);
        $finish;
    end
endmodule