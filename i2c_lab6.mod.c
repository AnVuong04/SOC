#include <linux/module.h>
#define INCLUDE_VERMAGIC
#include <linux/build-salt.h>
#include <linux/elfnote-lto.h>
#include <linux/export-internal.h>
#include <linux/vermagic.h>
#include <linux/compiler.h>

BUILD_SALT;
BUILD_LTO_INFO;

MODULE_INFO(vermagic, VERMAGIC_STRING);
MODULE_INFO(name, KBUILD_MODNAME);

__visible struct module __this_module
__section(".gnu.linkonce.this_module") = {
	.name = KBUILD_MODNAME,
	.init = init_module,
#ifdef CONFIG_MODULE_UNLOAD
	.exit = cleanup_module,
#endif
	.arch = MODULE_ARCH_INIT,
};

#ifdef CONFIG_RETPOLINE
MODULE_INFO(retpoline, "Y");
#endif


static const struct modversion_info ____versions[]
__used __section("__versions") = {
	{ 0x7fffffff, "__aeabi_unwind_cpp_pr0" },
	{ 0x7fffffff, "_printk" },
	{ 0x7fffffff, "ioremap" },
	{ 0x7fffffff, "kobject_create_and_add" },
	{ 0x7fffffff, "iounmap" },
	{ 0x21bac8fa, "sysfs_create_group" },
	{ 0x7fffffff, "kobject_put" },
	{ 0x7fffffff, "kernel_kobj" },
	{ 0x314b20c8, "scnprintf" },
	{ 0x7fffffff, "arm_heavy_mb" },
	{ 0x3b6c41ea, "kstrtouint" },
	{ 0x3ea1b6e4, "__stack_chk_fail" },
	{ 0x7fffffff, "mutex_lock" },
	{ 0x7fffffff, "mutex_unlock" },
	{ 0x222e7ce2, "sysfs_streq" },
	{ 0x7fffffff, "sysfs_remove_group" },
	{ 0x69d6813f, "module_layout" },
};

MODULE_INFO(depends, "");

