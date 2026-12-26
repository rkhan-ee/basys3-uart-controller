`timescale 1ns / 1ps

module rx_fifo #(
    parameter int DATA_WIDTH = 8,
    parameter int DEPTH      = 8
) (
    input  logic                  clk,
    input  logic                  rst,      // Synchronous active-high reset
    input  logic                  wr_en,
    input  logic [DATA_WIDTH-1:0] din,
    input  logic                  rd_en,
    output logic [DATA_WIDTH-1:0] dout,
    output logic                  full,
    output logic                  empty,
    output logic                  overflow, // 1-cycle pulse if wr_en while full
    output logic                  underflow // 1-cycle pulse if rd_en while empty
);
    localparam int ADDR_WIDTH = $clog2(DEPTH);

    logic [DATA_WIDTH-1:0] mem [0:DEPTH-1];
    logic [ADDR_WIDTH-1:0] wr_ptr;
    logic [ADDR_WIDTH-1:0] rd_ptr;
    logic [ADDR_WIDTH:0]   count; // 0..DEPTH

    wire do_write = wr_en && !full;
    wire do_read  = rd_en && !empty;

    assign empty = (count == 0);
    assign full  = (count == DEPTH);
    assign dout  = mem[rd_ptr]; // First-word fall-through style read data

    always_ff @(posedge clk) begin
        if (rst) begin
            wr_ptr    <= '0;
            rd_ptr    <= '0;
            count     <= '0;
            overflow  <= 1'b0;
            underflow <= 1'b0;
        end else begin
            overflow  <= wr_en && full;
            underflow <= rd_en && empty;

            if (do_write) begin
                mem[wr_ptr] <= din;
                wr_ptr      <= (wr_ptr == DEPTH-1) ? '0 : (wr_ptr + 1'b1);
            end

            if (do_read) begin
                rd_ptr <= (rd_ptr == DEPTH-1) ? '0 : (rd_ptr + 1'b1);
            end

            case ({do_write, do_read})
                2'b10:   count <= count + 1'b1; // Write only
                2'b01:   count <= count - 1'b1; // Read only
                default: count <= count;        // Idle or simultaneous read+write
            endcase
        end
    end
endmodule