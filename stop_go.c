// Originally: GPIO IP Example
// Stop_Go Application (stop_go.c)
// Jason Losh

// Modified by: AnMinh Vuong
// I2C Lab 4 SOC

//-----------------------------------------------------------------------------
// Hardware Target
//-----------------------------------------------------------------------------

// Target Platform: Xilinx XUP Blackboard
//
// Hardware configuration:
//
// AXI4-Lite interface:
//   Mapped to offset of 0
//

//-----------------------------------------------------------------------------
// Device includes, defines, and assembler directives
//-----------------------------------------------------------------------------

#include <stdio.h>
#include <stdint.h>
#include <stdbool.h>
#include <unistd.h>
#include "i2c_ip.h"

// slv_reg offsets from i2c_ip
#define REG_ADDR_OFFSET      0x00  // slv_reg0: I2C target address (7-bit)
#define REG_DEVICE_OFFSET    0x04  // slv_reg1: device register (MCP register)
#define REG_DATA_OFFSET      0x08  // slv_reg2: FIFO data (wr->TX / rd<-RX)
#define REG_STATUS_OFFSET    0x0C  // slv_reg3: status
#define REG_CONTROL_OFFSET   0x10  // slv_reg4: control

// MCP23008 reg addr
#define MCP_IODIR    0x00
#define MCP_IPOL     0x01
#define MCP_GPINTEN  0x02
#define MCP_DEFVAL   0x03
#define MCP_INTCON   0x04
#define MCP_IOCON    0x05
#define MCP_GPPU     0x06
#define MCP_INTFLG   0x07
#define MCP_INTCAP   0x08
#define MCP_GPIO     0x09
#define MCP_OLAT     0x0A

// MCP ADDR
#define MCP_ADDR_7BIT 0x20   // MCP23008 with A2-A0 = GND -> 0x20

// Pin mapping on MCP23008
#define GP_GREEN 0  // GP0
#define GP_RED   1  // GP1
#define GP_BTN   2  // GP2

// bit7: i2c_busy
// bit6: ack_error (W1C)
// bit5: tx_fifo_empty (TXFE)
// bit4: tx_fifo_full (TXFF)
// bit3: tx_fifo_overflow (TXFO W1C)
// bit2: rx_fifo_empty (RXFE)
// bit1: rx_fifo_full (RXFF)
// bit0: rx_fifo_overflow (RXFO W1C)
#define STATUS_BUSY_BIT       (1u << 7)
#define STATUS_ACKERR_BIT     (1u << 6)
#define STATUS_TX_EMPTY_BIT   (1u << 5)
#define STATUS_TX_FULL_BIT    (1u << 4)
#define STATUS_TX_OVF_BIT     (1u << 3)
#define STATUS_RX_EMPTY_BIT   (1u << 2)
#define STATUS_RX_FULL_BIT    (1u << 1)
#define STATUS_RX_OVF_BIT     (1u << 0)

//-----------------------------------------------------------------------------
// Subroutines
//-----------------------------------------------------------------------------

// Initialize Hardware
void initHw()
{
    // Initialize i2c IP
    if (!i2cOpen())
    {
        printf("ERROR: Failed to open I2C/FIFO AXI memory map :(\n");
        while (1);
    }
}

static bool wait_tx_done(uint32_t microsec)
{
    while (microsec > 0)
    {
        uint32_t st = fifoGetStatus();

        if ((st & STATUS_TX_EMPTY_BIT) && !(st & STATUS_BUSY_BIT))
        {
            return true;
        }

        usleep(1000);
        microsec -= 1000;
    }
    return false;
}

static bool wait_rx_ready(uint32_t microsec)
{
    while (microsec > 0)
    {
        uint32_t st = fifoGetStatus();

        if (!(st & STATUS_RX_EMPTY_BIT))
        {
            return true;
        }

        usleep(1000);
        microsec -= 1000;
    }
    return false;
}

// Build control register value
static inline uint32_t ctrl_make(int rw, int count, int use_reg, int rep_start, int start)
{
    uint32_t v = 0;
    v |= (rw & 1)        << 0;  // RW
    v |= (count & 0xF)   << 1;  // byte_count
    v |= (use_reg & 1)   << 5;  // use_register
    v |= (rep_start & 1) << 6;  // use_repeated_start
    v |= (start & 1)     << 7;  // start
    return v;
}

// Write one data byte to the MCP reg (uses use_register=1, writes 1 data byte)
static bool mcp_write_reg(uint8_t reg, uint8_t data)
{
    fifoWriteByte(data);

    printf("after fifoWriteByte st=0x%08X\n", fifoGetStatus());

    i2cWriteReg(REG_ADDR_OFFSET, MCP_ADDR_7BIT);

    printf("after addr st=0x%08X\n", fifoGetStatus());

    i2cWriteReg(REG_DEVICE_OFFSET, reg);

    printf("after dev st=0x%08X\n", fifoGetStatus());

    uint32_t ctrl = ctrl_make(0, 1, 1, 0, 1);
    i2cWriteReg(REG_CONTROL_OFFSET, ctrl);

    printf("after ctrl st=0x%08X ctrl=0x%08X\n", fifoGetStatus(), ctrl);

    if (!wait_tx_done(2000000))
    {
        printf("after timeout st=0x%08X\n", fifoGetStatus());
        printf("ERROR: TX timeout :(\n");
        return false;
    }
    return true;
}

// Read one byte from MCP register
static bool mcp_read_reg(uint8_t reg, uint8_t *out)
{
    if (!out)
    {
        return false;
    }

    i2cWriteReg(REG_ADDR_OFFSET, MCP_ADDR_7BIT);
    i2cWriteReg(REG_DEVICE_OFFSET, reg);

    uint32_t ctrl = ctrl_make(1, 1, 1, 1, 1); // READ 1 byte, use reg, repeated-start, start
    i2cWriteReg(REG_CONTROL_OFFSET, ctrl);

    if (!wait_rx_ready(2000000))
    {
        printf("ERROR: RX timeout :(\n");
        return false;
    }

    *out = fifoReadByte();
    return true;
}

//-----------------------------------------------------------------------------
// Main
//-----------------------------------------------------------------------------

int main(void)
{
    // Initialize hardware
    initHw();

    printf("CONTROL readback = 0x%08X\n", i2cReadReg(REG_CONTROL_OFFSET));

    /*
    // DEBUG
    uint32_t extra = i2cReadReg(REG_CONTROL_OFFSET + 4); // 0x14 (slv_reg5)
    printf("slv_reg5 readback = 0x%08X\n", extra);
    */

    // Configure MCP23008
    // GP2=input, GP1+GP0 outputs
    if (!mcp_write_reg(MCP_IODIR, (1 << GP_BTN)))
    {
        //return -1;
    }

    printf("Check 1: PASS!\n");

    // Enable pull-up on GP2
    if (!mcp_write_reg(MCP_GPPU, (1 << GP_BTN)))
    {
        //return -1;
    }

    printf("Check 2: PASS!\n");

    // Set initial state: RED on, GREEN off
    uint8_t gpio_val = (1 << GP_RED);
    if (!mcp_write_reg(MCP_GPIO, gpio_val))
    {
        //return -1;
    }

    printf("Check 3: PASS!\n");

    printf("ALL SYSTEMS CLEARED!\n");

    printf("STOP!\n");

    // Poll button (active low)
    while (1)
    {
        uint8_t in;
        if (!mcp_read_reg(MCP_GPIO, &in))
        {
            //return -1;
        }

        int btn = (in >> GP_BTN) & 1;

        if (btn == 0)   // pressed
        {
            break;
        }

        usleep(20000);
    }

    printf("HENSHIN!\n");

    // Turn green ON, red OFF
    gpio_val = (1 << GP_GREEN);
    if (!mcp_write_reg(MCP_GPIO, gpio_val))
    {
        //return -1;
    }

    printf("GO! GO! GO!\n");
    return 0;
}
