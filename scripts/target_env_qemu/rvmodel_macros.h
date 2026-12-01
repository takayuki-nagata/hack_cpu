#ifndef RVMODEL_MACROS_H
#define RVMODEL_MACROS_H
#define _SAIL_MACROS_H

/* QEMU virt machine reference model macros:
 * - UART0 TX register: 0x10000000
 * - SiFive test finisher: 0x100000 (0x5555 = PASS/exit 0, 0x3333 = FAIL/exit 1)
 */
#define RVMODEL_HALT_PASS \
    la t0, begin_signature; \
    la t1, end_signature; \
    li t3, 0x10000000; \
1:  bgeu t0, t1, 4f; \
    lw t2, 0(t0); \
    li t4, 28; \
2:  srl t5, t2, t4; \
    andi t5, t5, 0xF; \
    li t6, 10; \
    blt t5, t6, 3f; \
    addi t5, t5, 7; \
3:  addi t5, t5, 48; \
    sb t5, 0(t3); \
    addi t4, t4, -4; \
    bge t4, zero, 2b; \
    li t5, 10; \
    sb t5, 0(t3); \
    addi t0, t0, 4; \
    j 1b; \
4:  li t0, 0x100000; \
    li t1, 0x5555; \
    sw t1, 0(t0); \
    j .;

#define RVMODEL_HALT_FAIL \
    li t0, 0x100000; \
    li t1, 0x3333; \
    sw t1, 0(t0); \
    j .;

#define RVMODEL_DATA_SECTION

#define RVMODEL_IO_WRITE_STR(_R1, _R2, _R3, _STR)
#define RVMODEL_IO_INIT(_R1, _R2, _R3)

#define RVMODEL_INTERRUPT_LATENCY 0
#define RVMODEL_TIMER_INT_SOON_DELAY 0

#define RVMODEL_SET_MEXT_INT
#define RVMODEL_CLR_MEXT_INT
#define RVMODEL_SET_MSW_INT
#define RVMODEL_CLR_MSW_INT
#define RVMODEL_SET_SEXT_INT
#define RVMODEL_CLR_SEXT_INT
#define RVMODEL_SET_SSW_INT
#define RVMODEL_CLR_SSW_INT

#endif
