`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/14/2025 02:29:42 AM
// Design Name: 
// Module Name: i2c_fsm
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


module i2c_fsm(
    input  logic clk,
    input  logic resetn,
    // 200 kHz
    input  logic   bit_tick,

    // Control register stuff
    input  logic ctrl_rw,                 // 1 = read, 0 = write
    input  logic [3:0] ctrl_byte_count,         // number of bytes to transfer
    input  logic ctrl_use_register,       // include register byte
    input  logic ctrl_use_repeated_start, // repeated start on reads
    input  logic ctrl_start,              // start transaction pulse (edge detected in AXI)

    // Device address + optional register
    input  logic [6:0] i2c_address,             // from slv_reg0[6:0]
    input  logic [7:0] i2c_register,            // from slv_reg1

    // TX FIFO
    input  logic [7:0] tx_fifo_rd_data,
    input  logic tx_fifo_empty,
    output logic tx_fifo_rd_req,

    // RX FIFO
    output logic [7:0] rx_fifo_wr_data,
    output logic rx_fifo_wr_req,

    // Status
    output logic busy,
    output logic ack_error,
    output logic clear_start,

    // I2C
    input  logic sda_in,
    input  logic scl_in,
    output logic sda_drive_low,  // drive low when 1, else high-Z
    output logic scl_drive_low,  // drive low when 1, else high-Z
    // Debug
    output logic [2:0] state_out,
    output logic [3:0] bit_cnt_out
);


    logic tick_d, tick_pulse;
    always_ff @(posedge clk) begin
        if (!resetn) begin
            tick_d <= 1'b0;
        end else begin
            tick_d <= bit_tick;
        end
    end
    assign tick_pulse = bit_tick & ~tick_d;

    // FSM
    typedef enum logic [2:0] {
        ST_IDLE      = 3'd0,
        ST_START     = 3'd1,
        ST_SEND      = 3'd2,
        ST_RESTART   = 3'd3,
        ST_RECV      = 3'd4,
        ST_STOP      = 3'd5,
        ST_GET_TX    = 3'd6
    } tstate_t;

    typedef enum logic [1:0] {
        BK_ADDR      = 2'd0,
        BK_REG       = 2'd1,
        BK_TXDATA    = 2'd2,
        BK_ADDR_RD2  = 2'd3      // second address after repeated start (read)
    } bytekind_t;

    tstate_t  st;
    bytekind_t bk;

    // phase 0-17:
    //   even phases -> SCL low (drive low)
    //   odd  phases -> SCL high (release)
    //   0..15 : data bits
    //   16    : ACK setup (SCL low)
    //   17    : ACK sample/commit (SCL high)
    
    logic [4:0] phase; // 0-17
    logic [7:0] shift_reg;
    logic [3:0] bytes_left;
    logic [2:0] bit_index;
    logic tx_pop_pending;

    assign bit_index  = 3'(7 - (phase >> 1));
    //assign bit_cnt_out = {1'b0, bit_index};

    // latching control
    logic rw_l, use_reg_l, use_rep_l;
    logic [3:0] bytecnt_l;

    // start queue
    logic start_sync1, start_sync2, start_pulse;
    logic start_queued;

    always_ff @(posedge clk) begin
        if (!resetn) begin
            start_sync1 <= 1'b0;
            start_sync2 <= 1'b0;
        end else begin
            start_sync1 <= ctrl_start;
            start_sync2 <= start_sync1;
        end
    end
    assign start_pulse = start_sync1 & ~start_sync2;

    logic sda_drv, scl_drv;
    assign sda_drive_low = sda_drv;  // 1=drive low, 0=release
    assign scl_drive_low = scl_drv;

    logic ack_error_latched;
    assign ack_error = ack_error_latched;

    logic [1:0] start_step;
    logic [1:0] stop_step;

    // RX ACK
    // READ: ACK (drive low) if more bytes remain after this one
    // NACK (release) on last byte.
    logic rx_ack_drive_low; // 1=drive low (ACK), 0=release (NACK)

    assign busy = (st != ST_IDLE) | start_queued;

    always_comb begin
        state_out = {st};
    end

    // MAIN FSM
    always_ff @(posedge clk) begin
        if (!resetn) begin
            st               <= ST_IDLE;
            bk               <= BK_ADDR;
            phase            <= 5'd0;
            shift_reg        <= 8'h00;
            bytes_left       <= 4'd0;

            rw_l             <= 1'b0;
            use_reg_l        <= 1'b0;
            use_rep_l        <= 1'b0;
            bytecnt_l        <= 4'd0;

            start_queued     <= 1'b0;

            sda_drv          <= 1'b0;
            scl_drv          <= 1'b0;

            ack_error_latched<= 1'b0;

            tx_fifo_rd_req   <= 1'b0;
            tx_pop_pending   <= 1'b0;
            rx_fifo_wr_req   <= 1'b0;
            rx_fifo_wr_data  <= 8'h00;

            clear_start      <= 1'b0;

            start_step       <= 2'd0;
            stop_step        <= 2'd0;
            rx_ack_drive_low <= 1'b0;
        end else begin
            // default one-cycle strobes
            tx_fifo_rd_req  <= 1'b0;
            rx_fifo_wr_req  <= 1'b0;
            clear_start     <= 1'b0;

            // queue a start if pulse while idle
            if (start_pulse && (st == ST_IDLE))
                start_queued <= 1'b1;
                
            if (st == ST_GET_TX) begin
                scl_drv <= 1'b1;   // hold SCL low
                sda_drv <= 1'b0;   // release SDA
            
                if (tx_fifo_empty) begin
                    st <= ST_STOP;
                    stop_step <= 2'd0;
                    tx_pop_pending <= 1'b0;
                end else begin
                    if (!tx_pop_pending) begin
                        // rd_req must be high going to the next clk edge
                        tx_fifo_rd_req  <= 1'b1;   // 1-cycle pulse
                        tx_pop_pending  <= 1'b1;
                    end else begin
                        shift_reg       <= tx_fifo_rd_data;
                        bk              <= BK_TXDATA;
                        phase           <= 5'd0;
                        tx_pop_pending  <= 1'b0;
            
                        // go to SEND (actual bit toggling will wait for next tick_pulse)
                        st <= ST_SEND;
                    end
                end
            end

            if (tick_pulse) begin
                unique case (st)

                    // IDLE
                    ST_IDLE: begin
                        scl_drv <= 1'b0;
                        sda_drv <= 1'b0;
                        phase   <= 5'd0;

                        if (start_queued) begin
                            start_queued      <= 1'b0;
                            clear_start       <= 1'b1;

                            // latch controls
                            rw_l      <= ctrl_rw;
                            use_reg_l <= ctrl_use_register;
                            use_rep_l <= ctrl_use_repeated_start;
                            bytecnt_l <= ctrl_byte_count;

                            bytes_left <= ctrl_byte_count;
                            ack_error_latched <= 1'b0;
                            tx_pop_pending <= 1'b0;

                            // prep for START
                            start_step <= 2'd0;
                            st <= ST_START;
                        end
                    end

                    // START: generates start to SEND address
                    // 0: SCL=H, SDA=H (released)
                    // 1: SCL=H, SDA=0 (drive low) => START occurs
                    // 2: SCL=L (drive low), SDA=0, then SEND address
                    ST_START: begin
                        unique case (start_step)
                            2'd0: begin
                                scl_drv    <= 1'b0; // release high
                                sda_drv    <= 1'b0; // release high
                                start_step <= 2'd1;
                            end
                            2'd1: begin
                                scl_drv    <= 1'b0; // keep high
                                sda_drv    <= 1'b1; // pull SDA low (start)
                                start_step <= 2'd2;
                            end
                            default: begin // 2'd2
                                scl_drv    <= 1'b1; // pull SCL low to start bit timing
                                sda_drv    <= 1'b1; // keep SDA low
                                // load address byte
                                shift_reg  <= {i2c_address, (rw_l && use_reg_l) ? 1'b0 : rw_l};
                                bk         <= BK_ADDR;
                                phase      <= 5'd0;
                                st         <= ST_SEND;
                            end
                        endcase
                    end

                    // REPEATED START
                    // 0: ensure SCL=L, SDA released -> prep
                    // 1: release SCL=H, SDA=H
                    // 2: SCL=H, SDA=0  => repeated START
                    // 3: pull SCL low then send address(read)
                    // ----------------------------
                    ST_RESTART: begin
                        unique case (start_step)
                            2'd0: begin
                                scl_drv    <= 1'b1; // hold SCL low
                                sda_drv    <= 1'b0; // release SDA (let it rise)
                                start_step <= 2'd1;
                            end
                            2'd1: begin
                                scl_drv    <= 1'b0; // release SCL high
                                sda_drv    <= 1'b0; // keep SDA high
                                start_step <= 2'd2;
                            end
                            2'd2: begin
                                scl_drv    <= 1'b0; // SCL high
                                sda_drv    <= 1'b1; // SDA low -> repeated start
                                start_step <= 2'd3;
                            end
                            default: begin // 2'd3
                                scl_drv    <= 1'b1; // SCL low
                                sda_drv    <= 1'b1; // SDA low
                                shift_reg  <= {i2c_address, 1'b1}; // address + read
                                bk         <= BK_ADDR_RD2;
                                phase      <= 5'd0;
                                st         <= ST_SEND;
                            end
                        endcase
                    end

                    // GET_TX: request a TX FIFO byte, then latch it on a later tick
                    // possibly interfering with FIFO
                    ST_GET_TX: begin
                    /*
                        // keep bus in 'SCL low, SDA released' while fetch
                        scl_drv <= 1'b1;
                        sda_drv <= 1'b0;
                    
                        if (tx_fifo_empty) begin
                            st <= ST_STOP;
                            stop_step <= 2'd0;
                    
                            tx_pop_pending <= 1'b0;
                        end else begin
                            if (!tx_pop_pending) begin
                                // Phase A: assert rd_req so FIFO will see it HIGH at the NEXT clk edge
                                tx_fifo_rd_req <= 1'b1;
                                tx_pop_pending <= 1'b1;
                    
                            end else begin
                                // Phase B: FIFO has now popped on the clk edge between ticks; latch its output
                                shift_reg <= tx_fifo_rd_data;
                                bk        <= BK_TXDATA;
                                phase     <= 5'd0;
                    
                                tx_pop_pending <= 1'b0;
                                st <= ST_SEND;
                            end
                        end
                        */
                    end 

                    // SEND: byte transmit + ACK sample
                    ST_SEND: begin
                        // SCL derived from phase: even -> low, odd -> high
                        scl_drv <= (phase[0] == 1'b0);

                        if (phase < 5'd16) begin
                            // data bits
                            if (phase[0] == 1'b0) begin
                                // SCL low: update SDA for next bit
                                sda_drv <= ~shift_reg[bit_index];
                            end
                            // SCL high: hold SDA stable (no assignment needed)
                            phase <= phase + 5'd1;
                        end else if (phase == 5'd16) begin
                            // ACK setup (SCL low): release SDA
                            scl_drv <= 1'b1;
                            sda_drv <= 1'b0;
                            phase   <= 5'd17;
                        end else begin
                            // phase == 17: ACK sample on SCL high
                            // release SCL high
                            scl_drv <= 1'b0;

                            if (sda_in) begin
                                // NACK
                                ack_error_latched <= 1'b1;
                                st <= ST_STOP;
                                stop_step <= 2'd0;
                            end else begin
                                // ACK OK: decide what comes next based on what we just sent
                                unique case (bk)
                                    BK_ADDR: begin
                                        if (use_reg_l) begin
                                            shift_reg <= i2c_register;
                                            bk        <= BK_REG;
                                            phase     <= 5'd0;
                                            st        <= ST_SEND;
                                        end else if (!rw_l) begin
                                            // write w/o reg => data bytes
                                            if (bytes_left == 0) begin
                                                st <= ST_STOP; stop_step <= 2'd0;
                                            end else begin
                                                st <= ST_GET_TX;
                                            end
                                        end else begin
                                            // read w/o reg => receive bytes immediately
                                            if (bytes_left == 0) begin
                                                st <= ST_STOP; stop_step <= 2'd0;
                                            end else begin
                                                phase <= 5'd0;
                                                st    <= ST_RECV;
                                            end
                                        end
                                    end

                                    BK_REG: begin
                                        if (rw_l) begin
                                            // read-after-reg
                                            if (bytes_left == 0) begin
                                                st <= ST_STOP; stop_step <= 2'd0;
                                            end else if (use_rep_l) begin
                                                // repeated start then send read address
                                                start_step <= 2'd0;
                                                st <= ST_RESTART;
                                            end else begin
                                                // no repeated start path: stop (matches your old behavior)
                                                st <= ST_STOP; stop_step <= 2'd0;
                                            end
                                        end else begin
                                            // write-after-reg => data bytes
                                            if (bytes_left == 0) begin
                                                st <= ST_STOP; stop_step <= 2'd0;
                                            end else begin
                                                st <= ST_GET_TX;
                                            end
                                        end
                                    end

                                    BK_ADDR_RD2: begin
                                        // second address (read) ACKed => receive bytes
                                        if (bytes_left == 0) begin
                                            st <= ST_STOP; stop_step <= 2'd0;
                                        end else begin
                                            phase <= 5'd0;
                                            st    <= ST_RECV;
                                        end
                                    end

                                    BK_TXDATA: begin
                                        // data byte sent and ACKed
                                        if (bytes_left != 0)
                                            bytes_left <= bytes_left - 1'b1;

                                        // If that was the last byte, stop; otherwise fetch next
                                        if (bytes_left <= 1) begin
                                            st <= ST_STOP; stop_step <= 2'd0;
                                        end else begin
                                            st <= ST_GET_TX;
                                        end
                                    end

                                    default: begin
                                        st <= ST_STOP; stop_step <= 2'd0;
                                    end
                                endcase
                            end
                            // reset phase when leaving SEND (or also safe to reset when re-entering)
                            phase <= 5'd0;
                        end
                    end

                    // RECV: byte receiver + ACK/NACK
                    ST_RECV: begin
                        // SCL from phase: even = low, odd = high
                        scl_drv <= (phase[0] == 1'b0);

                        if (phase < 5'd16) begin
                            // during read bits, always release SDA
                            sda_drv <= 1'b0;

                            if (phase[0] == 1'b1) begin
                                // SCL high: sample data bit
                                shift_reg[bit_index] <= sda_in;
                            end

                            phase <= phase + 5'd1;
                        end else if (phase == 5'd16) begin
                            // ACK/NACK setup on SCL low
                            scl_drv <= 1'b1; // force low
                            // NACK on last byte (release), ACK otherwise (drive low)
                            rx_ack_drive_low <= (bytes_left == 1) ? 1'b0 : 1'b1;
                            sda_drv <= (bytes_left == 1) ? 1'b0 : 1'b1;
                            phase   <= 5'd17;
                        end else begin
                            // phase = 17: clock ACK/NACK on SCL high and commit the byte
                            scl_drv <= 1'b0;
                            sda_drv <= rx_ack_drive_low;

                            // write to RX FIFO
                            rx_fifo_wr_data <= shift_reg;
                            rx_fifo_wr_req  <= 1'b1;

                            // decrement remaining bytes and decide stop/continue
                            if (bytes_left != 0)
                                bytes_left <= bytes_left - 1'b1;

                            if (bytes_left <= 1) begin
                                st <= ST_STOP;
                                stop_step <= 2'd0;
                            end else begin
                                phase <= 5'd0;
                                st    <= ST_RECV;
                            end
                            phase <= 5'd0;
                        end
                    end

                    // STOP:
                    // 0: SCL=L, SDA=0
                    // 1: SCL=H, SDA=0
                    // 2: SCL=H, SDA=H (release) => STOP occurs
                    ST_STOP: begin
                        unique case (stop_step)
                            2'd0: begin
                                scl_drv   <= 1'b1; // SCL low
                                sda_drv   <= 1'b1; // SDA low
                                stop_step <= 2'd1;
                            end
                            2'd1: begin
                                scl_drv   <= 1'b0; // SCL high
                                sda_drv   <= 1'b1; // SDA still low
                                stop_step <= 2'd2;
                            end
                            default: begin
                                scl_drv   <= 1'b0; // SCL high
                                sda_drv   <= 1'b0; // release SDA high
                                st        <= ST_IDLE;
                                stop_step <= 2'd0;
                            end
                        endcase
                    end

                    default: begin
                        st <= ST_IDLE;
                    end
                endcase
            end
        end
    end

endmodule
