
`timescale 1 ns / 1 ps

	module i2cLab5_slave_lite_v1_0_AXI #
	(
		// Users to add parameters here

		// User parameters ends
		// Do not modify the parameters beyond this line

		// Width of S_AXI data bus
		parameter integer C_S_AXI_DATA_WIDTH	= 32,
		// Width of S_AXI address bus
		parameter integer C_S_AXI_ADDR_WIDTH	= 5
	)
	(
		// Users to add ports here

		// User ports ends
		// Do not modify the ports beyond this line

		// Global Clock Signal
		input wire  S_AXI_ACLK,
		// Global Reset Signal. This Signal is Active LOW
		input wire  S_AXI_ARESETN,
		// Write address (issued by master, acceped by Slave)
		input wire [C_S_AXI_ADDR_WIDTH-1 : 0] S_AXI_AWADDR,
		// Write channel Protection type. This signal indicates the
    		// privilege and security level of the transaction, and whether
    		// the transaction is a data access or an instruction access.
		input wire [2 : 0] S_AXI_AWPROT,
		// Write address valid. This signal indicates that the master signaling
    		// valid write address and control information.
		input wire  S_AXI_AWVALID,
		// Write address ready. This signal indicates that the slave is ready
    		// to accept an address and associated control signals.
		output wire  S_AXI_AWREADY,
		// Write data (issued by master, acceped by Slave) 
		input wire [C_S_AXI_DATA_WIDTH-1 : 0] S_AXI_WDATA,
		// Write strobes. This signal indicates which byte lanes hold
    		// valid data. There is one write strobe bit for each eight
    		// bits of the write data bus.    
		input wire [(C_S_AXI_DATA_WIDTH/8)-1 : 0] S_AXI_WSTRB,
		// Write valid. This signal indicates that valid write
    		// data and strobes are available.
		input wire  S_AXI_WVALID,
		// Write ready. This signal indicates that the slave
    		// can accept the write data.
		output wire  S_AXI_WREADY,
		// Write response. This signal indicates the status
    		// of the write transaction.
		output wire [1 : 0] S_AXI_BRESP,
		// Write response valid. This signal indicates that the channel
    		// is signaling a valid write response.
		output wire  S_AXI_BVALID,
		// Response ready. This signal indicates that the master
    		// can accept a write response.
		input wire  S_AXI_BREADY,
		// Read address (issued by master, acceped by Slave)
		input wire [C_S_AXI_ADDR_WIDTH-1 : 0] S_AXI_ARADDR,
		// Protection type. This signal indicates the privilege
    		// and security level of the transaction, and whether the
    		// transaction is a data access or an instruction access.
		input wire [2 : 0] S_AXI_ARPROT,
		// Read address valid. This signal indicates that the channel
    		// is signaling valid read address and control information.
		input wire  S_AXI_ARVALID,
		// Read address ready. This signal indicates that the slave is
    		// ready to accept an address and associated control signals.
		output wire  S_AXI_ARREADY,
		// Read data (issued by slave)
		output wire [C_S_AXI_DATA_WIDTH-1 : 0] S_AXI_RDATA,
		// Read response. This signal indicates the status of the
    		// read transfer.
		output wire [1 : 0] S_AXI_RRESP,
		// Read valid. This signal indicates that the channel is
    		// signaling the required read data.
		output wire  S_AXI_RVALID,
		// Read ready. This signal indicates that the master can
    		// accept the read data and response information.
    	input wire S_AXI_RREADY,
		output wire [3:0] wr_index_out,
        output wire [3:0] rd_index_out,
        output wire TEST_OUT,
        input wire sda_in,
        input wire scl_in,
        output wire sda_output,
        output wire scl_output,
        output wire [2:0] state_output,
        output wire ack_error
	);

	// AXI4LITE signals
	//reg [C_S_AXI_ADDR_WIDTH-1 : 0] 	axi_awaddr;
	reg  	axi_awready;
	reg  	axi_wready;
	reg [1 : 0] 	axi_bresp;
	reg  	axi_bvalid;
	//reg [C_S_AXI_ADDR_WIDTH-1 : 0] 	axi_araddr; //1
	//reg  	axi_arready;
	reg [1 : 0] 	axi_rresp;
	reg  	axi_rvalid;
	reg [C_S_AXI_DATA_WIDTH-1:0] axi_rdata;

	// Example-specific design signals
	// local parameter for addressing 32 bit / 64 bit C_S_AXI_DATA_WIDTH
	// ADDR_LSB is used for addressing 32/64 bit registers/memories
	// ADDR_LSB = 2 for 32 bits (n downto 2)
	// ADDR_LSB = 3 for 64 bits (n downto 3)
	localparam integer ADDR_LSB = (C_S_AXI_DATA_WIDTH/32) + 1;
	localparam integer OPT_MEM_ADDR_BITS = 2;
	//----------------------------------------------
	//-- Signals for user logic register space example
	//------------------------------------------------
	//-- Number of Slave Registers 8
	reg [C_S_AXI_DATA_WIDTH-1:0]	slv_reg0;
	reg [C_S_AXI_DATA_WIDTH-1:0]	slv_reg1;
	reg [C_S_AXI_DATA_WIDTH-1:0]	slv_reg2;
	reg [C_S_AXI_DATA_WIDTH-1:0]	slv_reg3;
	reg [C_S_AXI_DATA_WIDTH-1:0]	slv_reg4;
	reg [C_S_AXI_DATA_WIDTH-1:0]	slv_reg5;
	reg [C_S_AXI_DATA_WIDTH-1:0]	slv_reg6;
	reg [C_S_AXI_DATA_WIDTH-1:0]	slv_reg7;
	
	reg [C_S_AXI_ADDR_WIDTH-1:0] raddr;
	
	// FIFO
    wire [7:0] fifo_rd_data;
    wire fifo_empty, fifo_full, overflow;
    wire [3:0] wr_index, rd_index;
    wire [7:0] status_reg;  // status
    
    wire [7:0] rx_fifo_rd_data;
    wire [7:0] rx_fifo_wr_data;
    wire rx_fifo_empty;
    wire rx_fifo_full;
    wire rx_fifo_overflow;
    wire [3:0] rx_wr_index, rx_rd_index;
    
    // I2C status wires from FSM
    wire i2c_busy;
    wire i2c_ack_error;
    wire clear_start;
    wire busy_comb = i2c_busy;
	

	// I/O Connections assignments
	
	wire ctrl_rw;
    wire [3:0] ctrl_byte_count;
    wire ctrl_use_register;
    wire ctrl_use_repeated_start;
    wire ctrl_start_raw;
    wire ctrl_test_out;
    wire start_allowed;
    
    integer byte_index;
    
    
    assign ctrl_rw                  = slv_reg4[0];
    assign ctrl_byte_count          = slv_reg4[4:1];
    assign ctrl_use_register        = slv_reg4[5];
    assign ctrl_use_repeated_start  = slv_reg4[6];
    assign ctrl_test_out            = slv_reg4[8];
    
    /*
    assign start_allowed = ~i2c_busy & (
        // WRITE
        ((ctrl_rw == 1'b0) && ~fifo_empty) ||
        // READ
        ((ctrl_rw == 1'b1) && (ctrl_use_register ? ~fifo_empty : 1'b1)));
    */
    
    wire need_tx_bytes = (ctrl_rw == 1'b0) && (ctrl_byte_count != 0);
    assign start_allowed = ~i2c_busy && (!need_tx_bytes || ~fifo_empty);
    
	assign S_AXI_AWREADY	= axi_awready;
	assign S_AXI_WREADY	= axi_wready;
	assign S_AXI_BRESP	= axi_bresp;
	assign S_AXI_BVALID	= axi_bvalid;
	//assign S_AXI_ARREADY	= axi_arready;
	assign S_AXI_RDATA   = axi_rdata;
	assign S_AXI_RRESP	= axi_rresp;
	assign S_AXI_RVALID	= axi_rvalid;
	
	//state machine varibles 
	reg clear_tx_overflow;
    reg clear_rx_overflow;
    reg clear_i2c_ack_error;
    reg txfo_reg;               // TX FIFO overflow latched (W1C)
    reg rxfo_reg;               // RX FIFO overflow latched (W1C)
    reg ack_error_reg;          // ACK error latched (W1C)
	
	// Declarations stop
    
    
    // RX FIFO write request
    wire rx_fifo_wr_req;
	
	// Rest of code here
	
	// AXI write
	wire wr_add_data_valid = S_AXI_AWVALID && S_AXI_WVALID;
    reg aw_en;
    
    always_ff @(posedge S_AXI_ACLK) begin
        if (!S_AXI_ARESETN) begin
            axi_awready <= 1'b0;
            aw_en       <= 1'b1;
        end else begin
            if (wr_add_data_valid && ~axi_awready && aw_en) begin
                axi_awready <= 1'b1;
                aw_en       <= 1'b0;
            end else if (S_AXI_BREADY && axi_bvalid) begin
                axi_awready <= 1'b0;
                aw_en       <= 1'b1;
            end else begin
                axi_awready <= 1'b0;
            end
        end
    end
        
    always_ff @(posedge S_AXI_ACLK) begin
         if (!S_AXI_ARESETN)
            axi_wready <= 1'b0;
         else
            axi_wready <= (wr_add_data_valid && ~axi_wready && aw_en);
    end
    
    reg busy_d;
    always_ff @(posedge S_AXI_ACLK) begin
        if (!S_AXI_ARESETN) busy_d <= 1'b0;
        else
            busy_d <= i2c_busy;
    end
    
    wire busy_rise = i2c_busy & ~busy_d;

        
    // capture write
    reg [C_S_AXI_ADDR_WIDTH-1:0] waddr;
    always_ff @(posedge S_AXI_ACLK) begin
        if (!S_AXI_ARESETN)
            waddr <= '0;
        else if (wr_add_data_valid && ~axi_awready && aw_en)
            waddr <= S_AXI_AWADDR;
    end
        
    wire wr = wr_add_data_valid && axi_awready && axi_wready;
    wire [2:0] wdec = waddr[ADDR_LSB+OPT_MEM_ADDR_BITS:ADDR_LSB];
    wire tx_wr_pulse = wr && (wdec == 3'h2) && S_AXI_WSTRB[0];
    
    wire clear_tx_overflow_req = wr && (wdec == 3'h3) && S_AXI_WSTRB[0] && S_AXI_WDATA[3];
    wire clear_rx_overflow_req = wr && (wdec == 3'h3) && S_AXI_WSTRB[0] && S_AXI_WDATA[0];
    wire clear_i2c_ack_error_req = wr && (wdec == 3'h3) && S_AXI_WSTRB[0] && S_AXI_WDATA[6];
        
    
    always_ff @(posedge S_AXI_ACLK) begin
        if (!S_AXI_ARESETN) begin
            slv_reg0   <= 0;
            slv_reg1   <= 0;
            slv_reg2   <= 0;
            slv_reg3   <= 0;
            slv_reg4   <= 0;
            slv_reg5   <= 0;
            slv_reg6   <= 0;
            slv_reg7   <= 0;
        
            //axi_bvalid <= 1'b0;
            //axi_bresp  <= 2'b00;
        end else begin
            // clear bvalid when master accepts response
            //if (axi_bvalid && S_AXI_BREADY)
                //axi_bvalid <= 1'b0;
        
            // do register write ONLY on true handshake
            if (wr) begin
                case (wdec)
                    3'h0: for (byte_index=0; byte_index < 4; byte_index=byte_index+1)
                        if (S_AXI_WSTRB[byte_index])
                            slv_reg0[(byte_index*8)+:8] <= S_AXI_WDATA[(byte_index*8)+:8];
        
                    3'h1: for (byte_index=0; byte_index < 4; byte_index=byte_index+1)
                        if (S_AXI_WSTRB[byte_index])
                            slv_reg1[(byte_index*8)+:8] <= S_AXI_WDATA[(byte_index*8)+:8];
        
                    3'h2: if (S_AXI_WSTRB[0])
                        slv_reg2[7:0] <= S_AXI_WDATA[7:0];
        
                    3'h4: for (byte_index=0; byte_index < 4; byte_index=byte_index+1)
                        if (S_AXI_WSTRB[byte_index])
                            slv_reg4[(byte_index*8)+:8] <= S_AXI_WDATA[(byte_index*8)+:8];
        
                    3'h5: slv_reg5 <= 32'hDEADBEEF; //debug
                    default: ;
                endcase
        
              // write response
              //axi_bvalid <= 1'b1;
              //axi_bresp  <= 2'b00;
              
            end
        
            // START auto-clear
            if (busy_rise) begin
                slv_reg4[7] <= 1'b0;
            end
        end
    end
    
    wire wr_add_data_ready = axi_awready && axi_wready;

    always_ff @(posedge S_AXI_ACLK) begin
        if (!S_AXI_ARESETN) begin
            axi_bvalid <= 1'b0;
            axi_bresp  <= 2'b00;
        end else begin
            if (wr_add_data_valid && wr_add_data_ready && ~axi_bvalid) begin
                axi_bvalid <= 1'b1;
                axi_bresp  <= 2'b00;
            end else if (axi_bvalid && S_AXI_BREADY) begin
                axi_bvalid <= 1'b0;
            end
        end
    end
    
    //reg prev_start_sync;
    //wire start_pulse;

    
    // new start signal :(
    wire ctrl_start_to_fsm = slv_reg4[7] & start_allowed;
    
    //assign start_pulse = start_req_sync & ~prev_start_sync;
    
    // convert W1C requests into 1 cycle ??? what am i even doing
    always @(posedge S_AXI_ACLK) begin
        if (!S_AXI_ARESETN) begin
            clear_tx_overflow   <= 1'b0;
            clear_rx_overflow   <= 1'b0;
            clear_i2c_ack_error <= 1'b0;
        end else begin
            clear_tx_overflow   <= clear_tx_overflow_req;
            clear_rx_overflow   <= clear_rx_overflow_req;
            clear_i2c_ack_error <= clear_i2c_ack_error_req;
        end
    end
    
    // W1C flags to statuses
    always @(posedge S_AXI_ACLK) begin
        if (!S_AXI_ARESETN) begin
            txfo_reg <= 1'b0;
            rxfo_reg <= 1'b0;
            ack_error_reg <= 1'b0;
        end else begin
            // Set conditions
            if (overflow)           txfo_reg <= 1'b1;
            if (rx_fifo_overflow)   rxfo_reg <= 1'b1;
            if (i2c_ack_error)      ack_error_reg <= 1'b1;
    
            // W1C clear pulses
            if (clear_tx_overflow)      txfo_reg <= 1'b0;
            if (clear_rx_overflow)      rxfo_reg <= 1'b0;
            if (clear_i2c_ack_error)    ack_error_reg <= 1'b0;
        end
    end  

    // AXI read
    /*
    always @(posedge S_AXI_ACLK) begin
        if (!S_AXI_ARESETN) begin
            axi_araddr  <= 0;
            axi_arready <= 0;
            axi_rvalid  <= 0;
            axi_rresp   <= 2'b00;
            axi_rdata   <= 0;
            raddr       <= 0;
        end else begin
            if (S_AXI_ARVALID && !axi_rvalid) begin
                axi_arready <= 1;
                axi_araddr  <= S_AXI_ARADDR;
                raddr       <= S_AXI_ARADDR;
                axi_rvalid  <= 1;
                axi_rresp   <= 2'b00;
    
                case (S_AXI_ARADDR[ADDR_LSB+OPT_MEM_ADDR_BITS : ADDR_LSB])
                    3'h0: axi_rdata <= slv_reg0;
                    3'h1: axi_rdata <= slv_reg1;
                    3'h2: axi_rdata <= {24'h0, rx_fifo_rd_data};
                    3'h3: axi_rdata <= {24'h0, status_reg};
                    3'h4: axi_rdata <= slv_reg4;
                    default: axi_rdata <= 32'h00000000;
                endcase
            end else if (axi_rvalid && S_AXI_RREADY) begin
                axi_rvalid  <= 0;
                axi_arready <= 0;
            end
        end
    end
    */
    
    assign S_AXI_ARREADY = S_AXI_ARESETN && ~axi_rvalid;
    wire ar_hs = S_AXI_ARVALID && S_AXI_ARREADY;
    
    //AXI READ
    always_ff @(posedge S_AXI_ACLK) begin
        if (!S_AXI_ARESETN)
            raddr <= '0;
        else if (ar_hs)
            raddr <= S_AXI_ARADDR;
    end
    
    //wire rd = S_AXI_ARVALID && axi_arready && ~axi_rvalid;
    
    always_ff @(posedge S_AXI_ACLK) begin
        if (!S_AXI_ARESETN) begin
            axi_rvalid <= 1'b0;
            axi_rresp  <= 2'b00;
            axi_rdata  <= '0;
        end else begin
            if (ar_hs) begin
                axi_rvalid <= 1'b1;
                axi_rresp  <= 2'b00;
                case (S_AXI_ARADDR[ADDR_LSB+OPT_MEM_ADDR_BITS : ADDR_LSB])  // or raddr, either is fine here
                    3'h0: axi_rdata <= slv_reg0;
                    3'h1: axi_rdata <= slv_reg1;
                    3'h2: axi_rdata <= {24'h0, rx_fifo_rd_data};
                    3'h3: axi_rdata <= {24'h0, status_reg};
                    3'h4: axi_rdata <= slv_reg4;
                    default: axi_rdata <= 32'h0;
                endcase
            end else if (axi_rvalid && S_AXI_RREADY) begin
                axi_rvalid <= 1'b0;
            end
        end
    end

    //I2C and FIFO
    // map slv_reg to registers
    wire [7:0] reg_address = slv_reg0[7:0];    // I2C target address
    wire [7:0] reg_register = slv_reg1[7:0];   // device
    wire [7:0] reg_data = slv_reg2[7:0];       // data byte for TX/RX
    //wire [7:0] reg_control = slv_reg4[7:0];    // control bits

    // write/read trigger conditions
    //wire write_accepted = (S_AXI_AWVALID && S_AXI_WVALID && axi_awready && axi_wready);
    //wire data_write_event = wr && (wdec == 3'h2) && S_AXI_WSTRB[0];
    wire [2:0] rdec = raddr[ADDR_LSB+OPT_MEM_ADDR_BITS:ADDR_LSB];
    wire data_read_level = axi_rvalid && S_AXI_RREADY && (rdec == 3'h2) && !rx_fifo_empty;
    
    wire rx_pop = ar_hs && (S_AXI_ARADDR[ADDR_LSB+OPT_MEM_ADDR_BITS:ADDR_LSB] == 3'h2) && !rx_fifo_empty;
    
    wire wr_pulse;
    wire rd_pulse;
    
    // TX
    edge_detector wr_edge (
        .clk(S_AXI_ACLK),
        .signal_in(tx_wr_pulse),
        .pulse_out(wr_pulse)
    );
    
    // RX
    edge_detector rd_edge (
        .clk(S_AXI_ACLK),
        .signal_in(data_read_level),
        .pulse_out(rd_pulse)
    );
    
    reg tx_realign_q, rx_realign_q;

    wire tx_realign = fifo_empty && (wr_index == 4'hF) && (rd_index == 4'hF);
    wire rx_realign = rx_fifo_empty && (rx_wr_index == 4'hF) && (rx_rd_index == 4'hF);
    
    always_ff @(posedge S_AXI_ACLK) begin
        if (!S_AXI_ARESETN) begin
            tx_realign_q <= 1'b0;
            rx_realign_q <= 1'b0;
        end else begin
            tx_realign_q <= tx_realign;
            rx_realign_q <= rx_realign;
        end
    end
    
    wire tx_soft_reset = tx_realign & ~tx_realign_q;  // 1-cycle pulse
    wire rx_soft_reset = rx_realign & ~rx_realign_q;  // 1-cycle pulse
    
    wire tx_fifo_rd_req;

    fifo tx_fifo (
        .clk(S_AXI_ACLK),
        .reset((~S_AXI_ARESETN) | tx_soft_reset),
        .wr_data(S_AXI_WDATA[7:0]),
        .wr_request(tx_wr_pulse),
        .rd_request(tx_fifo_rd_req),
        .clear_overflow_request(clear_tx_overflow),
        .rd_data(fifo_rd_data),
        .empty(fifo_empty),
        .full(fifo_full),
        .overflow(overflow),
        .wr_index(wr_index),
        .rd_index(rd_index)
    );

    fifo rx_fifo (
        .clk(S_AXI_ACLK),
        .reset((~S_AXI_ARESETN) | rx_soft_reset),
        .wr_data(rx_fifo_wr_data),
        .wr_request(rx_fifo_wr_req),
        .rd_request(rx_pop),
        .clear_overflow_request(clear_rx_overflow),
        .rd_data(rx_fifo_rd_data),
        .empty(rx_fifo_empty),
        .full(rx_fifo_full),
        .overflow(rx_fifo_overflow),
        .wr_index(rx_wr_index),
        .rd_index(rx_rd_index)
    );
    
    wire sda_drive_low;
    wire scl_drive_low;
    
    
    // These will be tied to the top-level ports in the wrapper/BD:
    
    reg [8:0] clkdiv_cnt = 0;
    reg bit_tick_200khz = 0;
    
    wire [2:0] state_debug;

    i2c_fsm i2c_fsm (
        .clk                    (S_AXI_ACLK),
        .resetn                 (S_AXI_ARESETN),
        .bit_tick               (bit_tick_200khz),
        .ctrl_rw                (ctrl_rw),
        .ctrl_byte_count        (ctrl_byte_count),
        .ctrl_use_register      (ctrl_use_register),
        .ctrl_use_repeated_start(ctrl_use_repeated_start),
        .ctrl_start             (ctrl_start_to_fsm),
        .i2c_address            (slv_reg0[6:0]),
        .i2c_register           (slv_reg1[7:0]),
        .tx_fifo_rd_data        (fifo_rd_data),
        .tx_fifo_empty          (fifo_empty),
        .tx_fifo_rd_req         (tx_fifo_rd_req),
        .rx_fifo_wr_data        (rx_fifo_wr_data),
        .rx_fifo_wr_req         (rx_fifo_wr_req),
        .busy                   (i2c_busy),
        .ack_error              (i2c_ack_error),
        .clear_start            (clear_start),
        .sda_in                 (sda_in),
        .scl_in                 (scl_in),
        .sda_drive_low          (sda_drive_low),
        .scl_drive_low          (scl_drive_low),
        .state_out              (state_debug),
        .bit_cnt_out            (/*DEBUG*/)
    );
    
    
    //assign SDA_IO = sda_drive_low ? 1'b0 : 1'bz;
    //assign SCL_IO = scl_drive_low ? 1'b0 : 1'bz;
    
    //assign SDA_IO = sda_drive_low;
    //assign SCL_IO = scl_drive_low;
    
    assign sda_output = sda_drive_low;   // 1 => drive SDA low, 0 => release
    assign scl_output = scl_drive_low;   // 1 => drive SCL low, 0 => release
    
    //assign SDA_IO = sda_drive_low;
    //assign SCL_IO = scl_drive_low;
    
    //assign SDA_IO = 1'bz;
    //assign SCL_IO = 1'bz;
    
    
    // 100 MHz / (200k*2) = 250 clock cycles per toggle
    localparam integer DIV_200KHZ = 250;
    
    always @(posedge S_AXI_ACLK) begin
        if (!S_AXI_ARESETN) begin
            clkdiv_cnt <= 0;
            bit_tick_200khz <= 0;
        end else begin
            if (clkdiv_cnt == (DIV_200KHZ-1)) begin
                clkdiv_cnt <= 0;
                bit_tick_200khz <= ~bit_tick_200khz;
            end else begin
                clkdiv_cnt <= clkdiv_cnt + 1;
            end
        end
    end

    // status
    assign status_reg = {
        busy_comb,        // bit7 new busy signal
        ack_error_reg,   // bit6 (W1C)
        fifo_empty,      // bit5  TXFE
        fifo_full,       // bit4  TXFF
        txfo_reg,        // bit3  TXFO (W1C)
        rx_fifo_empty,   // bit2  RXFE
        rx_fifo_full,    // bit1  RXFF
        rxfo_reg         // bit0  RXFO (W1C)
    };
    
    assign wr_index_out = wr_index;
    assign rd_index_out = rd_index;
    
    // assign TEST_OUT = ctrl_test_out ? bit_tick_200khz : 1'b0;
    
    // assign SDA_IO = sda_in;
    // assign SCL_IO = scl_in;
    
    wire any_drive_low = scl_drive_low | sda_drive_low;
    
    assign state_output = state_debug;
    
    // debug
    // assign TEST_OUT = slv_reg4[7];
    // assign TEST_OUT = i2c_busy;
    // assign TEST_OUT = fifo_empty;
    // assign TEST_OUT = start_allowed;
    // assign TEST_OUT = start_pulse;
    // assign TEST_OUT = start_pulse & start_allowed;
    // assign TEST_OUT = scl_in;
    // assign TEST_OUT = start_req_axi & start_allowed;
    // assign TEST_OUT = busy_comb;
    // assign TEST_OUT = ctrl_start_to_fsm;
    
    //assign TEST_OUT = any_drive_low;
    // assign TEST_OUT = i2c_ack_error;
    
    assign ack_error = i2c_ack_error;
    
     assign TEST_OUT = bit_tick_200khz;

	// User logic ends

	endmodule
