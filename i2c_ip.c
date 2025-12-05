// GPIO IP Example
// GPIO IP Library (gpio_ip.c)
// Jason Losh

//-----------------------------------------------------------------------------
// Hardware Target
//-----------------------------------------------------------------------------

// Target Platform: Xilinx XUP Blackboard

// AXI4-Lite interface: 
//   Mapped to offset of 0
//
// IRQ interface:
//   IRQ_F2P[2] is used as the interrupt interface to the PS
//
// GPIO interface:
//   GPIO[31-0] is used as a general purpose GPIO p

//-----------------------------------------------------------------------------


#include <stdint.h>          // C99 integer types -- uint32_t
#include <stdbool.h>         // bool
#include <fcntl.h>           // open
#include <sys/mman.h>        // mmap
#include <unistd.h>          // close
#include "address_map.h"     // address map
#include "i2c_ip.h"          // gpio
#include "gpio_regs.h"       // registers

//-----------------------------------------------------------------------------
// Global variables
//-----------------------------------------------------------------------------

static int mem_fd = -1;
uint32_t *base;

#define REG_ADDR_OFFSET      0x00  // slv_reg0: I2C target address
#define REG_DEVICE_OFFSET    0x04  // slv_reg1: I2C device register
#define REG_DATA_OFFSET      0x08  // slv_reg2: FIFO data
#define REG_STATUS_OFFSET    0x0C  // slv_reg3: FIFO status
#define REG_CONTROL_OFFSET   0x10  // slv_reg4: Control bits

//-----------------------------------------------------------------------------
// Subroutines
//-----------------------------------------------------------------------------

bool i2cOpen()
{
    // Open /dev/mem
    int file = open("/dev/mem", O_RDWR | O_SYNC);
    bool bOK = (file >= 0);
    if (bOK)
    {
        // Create a map from the physical memory location of
        // /dev/mem at an offset to LW avalon interface
        // with an aperature of SPAN_IN_BYTES bytes
        // to any location in the virtual 32-bit memory space of the process
        base = mmap(NULL, SPAN_IN_BYTES, PROT_READ | PROT_WRITE, MAP_SHARED,
                    file, I2C_OFFSET);
        bOK = (base != MAP_FAILED);

        // Close /dev/mem
        close(file);
    }
    return bOK;
}

void i2cWriteReg(uint32_t offset, uint32_t value)
{
    *(base + (offset >> 2)) = value;
}

uint32_t i2cReadReg(uint32_t offset)
{
    return *(base + (offset >> 2));
}

void fifoWriteByte(uint8_t data)
{
    i2cWriteReg(REG_DATA_OFFSET, data);
}

uint8_t fifoReadByte(void)
{
    return (uint8_t)i2cReadReg(REG_DATA_OFFSET);
}

uint32_t fifoGetStatus(void)
{
    return i2cReadReg(REG_STATUS_OFFSET);
}

void fifoControl(uint32_t ctrl)
{
    i2cWriteReg(REG_CONTROL_OFFSET, ctrl);
}

