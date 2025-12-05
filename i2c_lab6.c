// i2c_lab6.c
#include <linux/init.h>
#include <linux/module.h>
#include <linux/kernel.h>
#include <linux/kobject.h>
#include <linux/sysfs.h>
#include <linux/string.h>
#include <linux/mutex.h>
#include <linux/io.h>

MODULE_LICENSE("GPL");
MODULE_AUTHOR("AnMinh Vuong");
MODULE_DESCRIPTION("Lab6 I2C sysfs, might not work :(");

// ------------------------
// Hardware mapping (AXI I2C IP)
// ------------------------
#define AXI4_LITE_BASE       0x43C00000
#define I2C_BASE_OFFSET      0x00000000
#define I2C_PHYS_BASE        (AXI4_LITE_BASE + I2C_BASE_OFFSET)
#define I2C_SPAN_IN_BYTES    0x00000020

// reg map
#define REG_ADDR_OFFSET      0x00  // slv_reg0
#define REG_DEVICE_OFFSET    0x04  // slv_reg1
#define REG_DATA_OFFSET      0x08  // slv_reg2 (TX write / RX read)
#define REG_STATUS_OFFSET    0x0C  // slv_reg3
#define REG_CONTROL_OFFSET   0x10  // slv_reg4

// status bits
#define STATUS_BUSY_BIT      (1u << 7)
#define STATUS_ACKERR_BIT    (1u << 6)
#define STATUS_TX_EMPTY_BIT  (1u << 5)
#define STATUS_TX_FULL_BIT   (1u << 4)
#define STATUS_TX_OVF_BIT    (1u << 3)
#define STATUS_RX_EMPTY_BIT  (1u << 2)
#define STATUS_RX_FULL_BIT   (1u << 1)
#define STATUS_RX_OVF_BIT    (1u << 0)

static u32 __iomem *base = NULL;

static inline void hw_write(u32 off, u32 val)
{
    if (base)
        iowrite32(val, base + (off >> 2));
}

static inline u32 hw_read(u32 off)
{
    if (base)
        return ioread32(base + (off >> 2));
    return 0;
}


// stored "register-like" state 
static DEFINE_MUTEX(i2c_lock);

static u8  g_address       = 0x00;   // 7-bit addr
static u8  g_reg           = 0x00;   // register byte
static u8  g_use_register  = 0;      // 0/1
static u8  g_use_rep_start = 0;      // 0/1
static u8  g_rw            = 0;      // 0=write, 1=read
static u8  g_byte_count    = 0;      // 0..15

static struct kobject *i2c_kobj;

// helpers
static int parse_u32(const char *buf, u32 *out)
{
    return kstrtou32(buf, 0, out);
}

static const char *rw_to_str(u8 rw)
{
    return rw ? "read" : "write";
}

static inline u32 ctrl_make(u8 rw, u8 count, u8 use_reg, u8 rep_start, u8 start)
{
    u32 v = 0;
    v |= (rw & 1)        << 0;
    v |= (count & 0xF)   << 1;
    v |= (use_reg & 1)   << 5;
    v |= (rep_start & 1) << 6;
    v |= (start & 1)     << 7;
    return v;
}


// mode (read/write)  (last written value)
static ssize_t mode_show(struct kobject *kobj, struct kobj_attribute *attr, char *buf)
{
    ssize_t n;
    mutex_lock(&i2c_lock);
    n = scnprintf(buf, PAGE_SIZE, "%s\n", rw_to_str(g_rw));
    mutex_unlock(&i2c_lock);
    return n;
}

static ssize_t mode_store(struct kobject *kobj, struct kobj_attribute *attr, const char *buf, size_t count)
{
    mutex_lock(&i2c_lock);
    if (sysfs_streq(buf, "read") || sysfs_streq(buf, "r") || sysfs_streq(buf, "1"))
        g_rw = 1;
    else if (sysfs_streq(buf, "write") || sysfs_streq(buf, "w") || sysfs_streq(buf, "0"))
        g_rw = 0;
    mutex_unlock(&i2c_lock);
    return count;
}

static struct kobj_attribute mode_attr = __ATTR(mode, 0664, mode_show, mode_store);


// byte_count (0-15) (last written value)
static ssize_t byte_count_show(struct kobject *kobj, struct kobj_attribute *attr, char *buf)
{
    ssize_t n;
    mutex_lock(&i2c_lock);
    n = scnprintf(buf, PAGE_SIZE, "%u\n", g_byte_count);
    mutex_unlock(&i2c_lock);
    return n;
}

static ssize_t byte_count_store(struct kobject *kobj, struct kobj_attribute *attr, const char *buf, size_t count)
{
    u32 v;
    if (parse_u32(buf, &v) == 0) {
        mutex_lock(&i2c_lock);
        g_byte_count = (v > 15) ? 15 : (u8)v;
        mutex_unlock(&i2c_lock);
    }
    return count;
}

static struct kobj_attribute byte_count_attr =
    __ATTR(byte_count, 0664, byte_count_show, byte_count_store);


// register (0-255 or "none") (last written value)
static ssize_t reg_show(struct kobject *kobj, struct kobj_attribute *attr, char *buf)
{
    ssize_t n;
    mutex_lock(&i2c_lock);
    if (!g_use_register)
        n = scnprintf(buf, PAGE_SIZE, "none\n");
    else
        n = scnprintf(buf, PAGE_SIZE, "0x%02X\n", g_reg);
    mutex_unlock(&i2c_lock);
    return n;
}

static ssize_t reg_store(struct kobject *kobj, struct kobj_attribute *attr, const char *buf, size_t count)
{
    u32 v;

    mutex_lock(&i2c_lock);

    if (sysfs_streq(buf, "none")) {
        g_use_register = 0;
        g_reg = 0;
        mutex_unlock(&i2c_lock);
        return count;
    }

    mutex_unlock(&i2c_lock);

    if (parse_u32(buf, &v) == 0) {
        mutex_lock(&i2c_lock);
        g_reg = (u8)(v & 0xFF);
        g_use_register = 1;
        mutex_unlock(&i2c_lock);
    }
    return count;
}

static struct kobj_attribute register_attr = __ATTR(register, 0664, reg_show, reg_store);

// address (0-127) (last written value)
static ssize_t address_show(struct kobject *kobj, struct kobj_attribute *attr, char *buf)
{
    ssize_t n;
    mutex_lock(&i2c_lock);
    n = scnprintf(buf, PAGE_SIZE, "0x%02X\n", g_address);
    mutex_unlock(&i2c_lock);
    return n;
}

static ssize_t address_store(struct kobject *kobj, struct kobj_attribute *attr, const char *buf, size_t count)
{
    u32 v;
    if (parse_u32(buf, &v) == 0) {
        mutex_lock(&i2c_lock);
        g_address = (u8)(v & 0x7F);
        mutex_unlock(&i2c_lock);
    }
    return count;
}

static struct kobj_attribute address_attr = __ATTR(address, 0664, address_show, address_store);

// use_repeated_start (true/false) (last written value)
static ssize_t use_repeated_start_show(struct kobject *kobj, struct kobj_attribute *attr, char *buf)
{
    ssize_t n;
    mutex_lock(&i2c_lock);
    n = scnprintf(buf, PAGE_SIZE, "%s\n", g_use_rep_start ? "true" : "false");
    mutex_unlock(&i2c_lock);
    return n;
}

static ssize_t use_repeated_start_store(struct kobject *kobj, struct kobj_attribute *attr, const char *buf, size_t count)
{
    mutex_lock(&i2c_lock);
    if (sysfs_streq(buf, "1") || sysfs_streq(buf, "true") || sysfs_streq(buf, "yes"))
        g_use_rep_start = 1;
    else if (sysfs_streq(buf, "0") || sysfs_streq(buf, "false") || sysfs_streq(buf, "no"))
        g_use_rep_start = 0;
    mutex_unlock(&i2c_lock);
    return count;
}

static struct kobj_attribute use_rep_attr = __ATTR(use_repeated_start, 0664, use_repeated_start_show, use_repeated_start_store);

// start: write any value; read "current status"
static ssize_t start_show(struct kobject *kobj, struct kobj_attribute *attr, char *buf)
{
    // lab says "current status" for start; return BUSY (0/1)
    u32 st = hw_read(REG_STATUS_OFFSET);
    return scnprintf(buf, PAGE_SIZE, "%u\n", (st & STATUS_BUSY_BIT) ? 1 : 0);
}

static ssize_t start_store(struct kobject *kobj, struct kobj_attribute *attr, const char *buf, size_t count)
{
    u32 v = 0;
    char reg_str[8];   // "0xFF" or "none"
    u32 ctrl;

    parse_u32(buf, &v);

    mutex_lock(&i2c_lock);

    if (v != 0) {
        // IP registers (address/register/control).
        hw_write(REG_ADDR_OFFSET,   (u32)g_address);
        hw_write(REG_DEVICE_OFFSET, (u32)g_reg);

        // start transaction (start=1)
        ctrl = ctrl_make(g_rw, g_byte_count, g_use_register, g_use_rep_start, 1);
        hw_write(REG_CONTROL_OFFSET, ctrl);

        if (g_use_register)
            scnprintf(reg_str, sizeof(reg_str), "0x%02X", g_reg);
        else
            scnprintf(reg_str, sizeof(reg_str), "none");

        pr_info("i2c_lab6: START: addr=0x%02X reg=%s rw=%s count=%u rep_start=%u\n",
                g_address, reg_str, rw_to_str(g_rw), g_byte_count, g_use_rep_start);
    }

    mutex_unlock(&i2c_lock);
    return count;
}

static struct kobj_attribute start_attr = __ATTR(start, 0664, start_show, start_store);

// tx_data: write pushes into TX FIFO (no read)
static ssize_t tx_data_store(struct kobject *kobj, struct kobj_attribute *attr,
                             const char *buf, size_t count)
{
    u32 v;
    if (parse_u32(buf, &v) == 0) {
        u32 st = hw_read(REG_STATUS_OFFSET);
        if (st & STATUS_TX_FULL_BIT) {
            pr_warn("i2c_lab6: tx_data: TX FIFO full\n");
        } else {
            hw_write(REG_DATA_OFFSET, (u32)(v & 0xFF));
        }
    }
    return count;
}

static struct kobj_attribute tx_data_attr = __ATTR(tx_data, 0220, NULL, tx_data_store);

// rx_data: read pops from HW RX FIFO, or -1 if empty
static ssize_t rx_data_show(struct kobject *kobj, struct kobj_attribute *attr, char *buf)
{
    //u32 val;
    bool have;

    u32 st = hw_read(REG_STATUS_OFFSET);
    if (st & STATUS_RX_EMPTY_BIT)
        return scnprintf(buf, PAGE_SIZE, "-1\n");

    // reading REG_DATA_OFFSET pops one byte in your AXI design
    u32 val = hw_read(REG_DATA_OFFSET) & 0xFF;
    return scnprintf(buf, PAGE_SIZE, "0x%02X\n", (unsigned)val);
}

static struct kobj_attribute rx_data_attr = __ATTR(rx_data, 0664, rx_data_show, NULL);

// attributes list
static struct attribute *i2c_attrs[] = {
    &mode_attr.attr,
    &byte_count_attr.attr,
    &register_attr.attr,
    &address_attr.attr,
    &use_rep_attr.attr,
    &start_attr.attr,
    &tx_data_attr.attr,
    &rx_data_attr.attr,
    NULL
};

static const struct attribute_group i2c_attr_group = {
    .attrs = i2c_attrs,
};

// module init/exit
static int __init i2c_lab6_init(void)
{
    int ret;

    pr_info("i2c_lab6: starting\n");

    base = ioremap(I2C_PHYS_BASE, I2C_SPAN_IN_BYTES);
    if (!base)
        return -ENODEV;

    i2c_kobj = kobject_create_and_add("i2c", kernel_kobj);
    if (!i2c_kobj) {
        iounmap(base);
        base = NULL;
        return -ENOMEM;
    }

    ret = sysfs_create_group(i2c_kobj, &i2c_attr_group);
    if (ret) {
        kobject_put(i2c_kobj);
        i2c_kobj = NULL;
        iounmap(base);
        base = NULL;
        return ret;
    }

    pr_info("i2c_lab6: loaded (should be /sys/kernel/i2c)\n");
    return 0;
}

static void __exit i2c_lab6_exit(void)
{
    if (base) {
        iounmap(base);
        base = NULL;
    }

    if (i2c_kobj) {
        sysfs_remove_group(i2c_kobj, &i2c_attr_group);
        kobject_put(i2c_kobj);
        i2c_kobj = NULL;
    }

    pr_info("i2c_lab6: unloaded\n");
}

module_init(i2c_lab6_init);
module_exit(i2c_lab6_exit);