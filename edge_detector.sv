`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: University of Texas - Arlington
// Engineer: AnMinh Vuong
// 
// Create Date: 10/12/2025 09:49:49 PM
// Design Name: 
// Module Name: edge_detector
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

module edge_detector (
    input clk,
    input signal_in,
    output pulse_out
);

    reg signal_prev;

    // track previous state
    always @(posedge clk) begin
        signal_prev <= signal_in;
    end

    // pos edge detect
    assign pulse_out = (signal_in & ~signal_prev);

endmodule