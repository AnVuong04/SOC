// GPIO IP Example
// GPIO IP Library (gpio_ip.h)
// Jason Losh

//-----------------------------------------------------------------------------
// Hardware Target
//-----------------------------------------------------------------------------

// Target Platform: Xilinx XUP Blackboard

// Hardware configuration:
//
// AXI4-Lite interface:
//   Mapped to offset of 0
//
// IRQ interface:
//   IRQ_F2P[2] is used as the interrupt interface to the PS
//
// GPIO interface:
//   GPIO[31-0] is used as a general purpose GPIO port

//-----------------------------------------------------------------------------

#ifndef I2C_H_
#define I2C_H_

#include <stdint.h>
#include <stdbool.h>

extern uint32_t *base;

//-----------------------------------------------------------------------------
// Subroutines
//-----------------------------------------------------------------------------

bool i2cOpen(void);

void i2cWriteReg(uint32_t offset, uint32_t value);
uint32_t i2cReadReg(uint32_t offset);

void fifoWriteByte(uint8_t data);
uint8_t fifoReadByte(void);
uint32_t fifoGetStatus(void);
void fifoControl(uint32_t ctrl);

#endif
