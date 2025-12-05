`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/16/2025 11:05:00 PM
// Design Name: 
// Module Name: Lab5
// Project Name: 
// Target Devices: 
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


module Lab5(
    input CLK100,
    output [9:0] LED,       // RGB1, RGB0, LED 9..0 placed from left to right
    output [2:0] RGB0,      
    output [2:0] RGB1,
    output [3:0] SS_ANODE,   // Anodes 3..0 placed from left to right
    output [7:0] SS_CATHODE, // Bit order: DP, G, F, E, D, C, B, A
    input [11:0] SW,         // SWs 11..0 placed from left to right
    input [3:0] PB,          // PBs 3..0 placed from left to right
    inout [23:0] GPIO,       // PMODA-C 1P, 1N, ... 3P, 3N order
    output [3:0] SERVO,      // Servo outputs
    output PDM_SPEAKER,      // PDM signals for mic and speaker
    input PDM_MIC_DATA,      
    output PDM_MIC_CLK,
    output ESP32_UART1_TXD,  // WiFi/Bluetooth serial interface 1
    input ESP32_UART1_RXD,
    output IMU_SCLK,         // IMU spi clk
    output IMU_SDI,          // IMU spi data input
    input IMU_SDO_AG,        // IMU spi data output (accel/gyro)
    input IMU_SDO_M,         // IMU spi data output (mag)
    output IMU_CS_AG,        // IMU cs (accel/gyro) 
    output IMU_CS_M,         // IMU cs (mag)
    input IMU_DRDY_M,        // IMU data ready (mag)
    input IMU_INT1_AG,       // IMU interrupt (accel/gyro)
    input IMU_INT_M,         // IMU interrupt (mag)
    output IMU_DEN_AG,       // IMU data enable (accel/gyro)
    inout [14:0]DDR_addr,
    inout [2:0]DDR_ba,
    inout DDR_cas_n,
    inout DDR_ck_n,
    inout DDR_ck_p,
    inout DDR_cke,
    inout DDR_cs_n,
    inout [3:0]DDR_dm,
    inout [31:0]DDR_dq,
    inout [3:0]DDR_dqs_n,
    inout [3:0]DDR_dqs_p,
    inout DDR_odt,
    inout DDR_ras_n,
    inout DDR_reset_n,
    inout DDR_we_n,
    inout FIXED_IO_ddr_vrn,
    inout FIXED_IO_ddr_vrp,
    inout [53:0]FIXED_IO_mio,
    inout FIXED_IO_ps_clk,
    inout FIXED_IO_ps_porb,
    inout FIXED_IO_ps_srstb
    );
     
    // Terminate all of the unused outputs or i/o's
    // assign LED = 10'b0000000000;
    //assign RGB0 = 3'b000;
    assign RGB1 = 3'b000;
    // assign SS_ANODE = 4'b0000;
    // assign SS_CATHODE = 8'b11111111;
    // assign GPIO = 24'bzzzzzzzzzzzzzzzzzzzzzzzz;
    assign SERVO = 4'b0000;
    assign PDM_SPEAKER = 1'b0;
    assign PDM_MIC_CLK = 1'b0;
    assign ESP32_UART1_TXD = 1'b0;
    assign IMU_SCLK = 1'b0;
    assign IMU_SDI = 1'b0;
    assign IMU_CS_AG = 1'b1;
    assign IMU_CS_M = 1'b1;
    assign IMU_DEN_AG = 1'b0;
    
    wire [3:0] wr_index_out;
    wire [3:0] rd_index_out;
    wire TEST_OUT;
    wire sda_in;
    wire scl_in;
    wire sda_output;
    wire scl_output;
    wire [2:0] state_output;
    wire ack_error;
    wire sda_new;
    wire scl_new;
    
    system_wrapper system_i (
        // Zynq PS DDR and fixed I/O pins
        .DDR_addr(DDR_addr),
        .DDR_ba(DDR_ba),
        .DDR_cas_n(DDR_cas_n),
        .DDR_ck_n(DDR_ck_n),
        .DDR_ck_p(DDR_ck_p),
        .DDR_cke(DDR_cke),
        .DDR_cs_n(DDR_cs_n),
        .DDR_dm(DDR_dm),
        .DDR_dq(DDR_dq),
        .DDR_dqs_n(DDR_dqs_n),
        .DDR_dqs_p(DDR_dqs_p),
        .DDR_odt(DDR_odt),
        .DDR_ras_n(DDR_ras_n),
        .DDR_reset_n(DDR_reset_n),
        .DDR_we_n(DDR_we_n),
        .FIXED_IO_ddr_vrn(FIXED_IO_ddr_vrn),
        .FIXED_IO_ddr_vrp(FIXED_IO_ddr_vrp),
        .FIXED_IO_mio(FIXED_IO_mio),
        .FIXED_IO_ps_clk(FIXED_IO_ps_clk),
        .FIXED_IO_ps_porb(FIXED_IO_ps_porb),
        .FIXED_IO_ps_srstb(FIXED_IO_ps_srstb),
        .wr_index_out(wr_index_out),
        .rd_index_out(rd_index_out),
        .TEST_OUT(TEST_OUT),
        //.SCL_IO(SCL_IO),
        //.SDA_IO(SDA_IO)
        //.TEST_OUT(GPIO[18]),
        .scl_in(scl_in),
        .sda_in(sda_in),
        .scl_output(scl_output),
        .sda_output(sda_output),
        .state_output(state_output),
        .ack_error(ack_error)
    );
    
    // PMOD Pin 17 (SDA)
    //assign GPIO[17] = SDA_IO;
    //assign SDA_IO   = GPIO[17];
    
    // PMOD Pin 18 (TEST_OUT)
    assign GPIO[18] = TEST_OUT;
    
    // PMOD Pin 19 (SCL)
    //assign GPIO[19] = SCL_IO;
    //assign SCL_IO   = GPIO[19];
    
    assign GPIO[17] = sda_output ? 1'b0 : 1'bz;
    assign GPIO[19] = scl_output ? 1'b0 : 1'bz;
    
    assign sda_new = ~sda_output;
    assign scl_new = ~scl_output;
    
    assign sda_in = GPIO[17];
    assign scl_in = GPIO[19];
    
    /*
        STATE OUTPUTS:
        ST_IDLE      = 3'd0,
        ST_START     = 3'd1,
        ST_SEND      = 3'd2,
        ST_RESTART   = 3'd3,
        ST_RECV      = 3'd4,
        ST_STOP      = 3'd5,
        ST_GET_TX    = 3'd6 grab next byte
        
        bit7 busy
        bit6 ack_error (latched/W1C)
        bit5 tx_empty
        bit4 tx_full
        bit3 tx_overflow (latched/W1C)
        bit2 rx_empty
        bit1 rx_full
        bit0 rx_overflow (latched/W1C)
    */
    
    // cmds for linux
    /*
        sudo rmmod i2c_lab6
        make
        sudo insmod i2c_lab6.ko
    
    
         ls -l /sys/kernel/i2c
        cat /sys/kernel/i2c/mode
        cat /sys/kernel/i2c/address
        cat /sys/kernel/i2c/register
        cat /sys/kernel/i2c/byte_count
        cat /sys/kernel/i2c/use_repeated_start
        cat /sys/kernel/i2c/start
        
        write + read back
        echo 0x20 > /sys/kernel/i2c/address
        cat /sys/kernel/i2c/address
        
        echo 0x09 > /sys/kernel/i2c/register
        cat /sys/kernel/i2c/register
        
        echo read > /sys/kernel/i2c/mode
        cat /sys/kernel/i2c/mode
        
        echo 1 > /sys/kernel/i2c/byte_count
        cat /sys/kernel/i2c/byte_count
        
        echo true > /sys/kernel/i2c/use_repeated_start
        cat /sys/kernel/i2c/use_repeated_start
        
        start trig:
        sudo dmesg -c > /dev/null   // clear kernel log so only your messages show
        echo 0x20 > /sys/kernel/i2c/address
        echo 0x09 > /sys/kernel/i2c/register
        echo write > /sys/kernel/i2c/mode
        echo 1 > /sys/kernel/i2c/byte_count
        echo false > /sys/kernel/i2c/use_repeated_start
        echo 0xAB > /sys/kernel/i2c/tx_data
        echo 1 > /sys/kernel/i2c/start // should feed back all info
        
        dmesg | tail -n 50
     
     */
    
    ila_0 your_instance_name (
        .clk(CLK100), // input wire clk
        .probe0(TEST_OUT), // input wire [0:0]  probe0  
        .probe1(scl_new), // input wire [0:0]  probe1 
        .probe2(sda_new), // input wire [0:0]  probe2 
        //.probe0(GPIO[18]), // input wire [0:0]  probe0  
        //.probe1(GPIO[19]), // input wire [0:0]  probe1 
        //.probe2(GPIO[17]), // input wire [0:0]  probe2 
        //.probe1(scl_in), // input wire [0:0]  probe1 
        //.probe2(scl_output), // input wire [0:0]  probe2 
        .probe3(wr_index_out), // input wire [3:0]  probe3
        .probe4(rd_index_out), // input wire [3:0]  probe4
        .probe5(state_output), // input wire [4:0]  probe5
        .probe6(ack_error) // input wire [0:0]  probe6
    );
    
endmodule
