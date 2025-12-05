`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: University of Texas - Arlington
// Engineer: AnMinh Vuong
// 
// Create Date: 10/12/2025 09:49:49 PM
// Design Name: 
// Module Name: fifo
// Project Name: Lab3
// Target Devices: RealDigital Blackboard
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

module fifo (
    input clk,
    input reset,
    input [7:0] wr_data,
    input wr_request,
    input rd_request,
    input clear_overflow_request,
    output [7:0] rd_data,
    output empty,
    output full,
    output reg overflow,
    output reg [3:0] wr_index,
    output reg [3:0] rd_index
);

    reg [7:0] mem [0:14];    // 15x8 memory

    // flags
    assign empty = wr_index == rd_index;
    assign full  = (wr_index + 1) == rd_index;

    // constant read data
    assign rd_data = (!empty) ? mem[rd_index % 15] : 8'h00;

    // sequential
    always @(posedge clk) begin
        if (reset) begin
            wr_index <= 0;
            rd_index <= 0;
            overflow <= 0;
        end 
        else begin
            // clear overflow req
            if (clear_overflow_request)
                overflow <= 0;

            // WRITE
            if (wr_request) begin
                if (!full) begin
                    mem[wr_index % 15] <= wr_data;
                    wr_index <= (wr_index + 1) & 4'hF; // wrap modulo 16
                end
                else begin
                    overflow <= 1;
                end
            end

            // READ
            if (rd_request && !empty) begin
                rd_index <= (rd_index + 1) & 4'hF; // wrap modulo 16
            end
        end
    end

endmodule