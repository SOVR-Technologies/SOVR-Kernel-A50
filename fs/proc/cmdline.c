#include <linux/fs.h>
#include <linux/init.h>
#include <linux/proc_fs.h>
#include <linux/seq_file.h>
#ifdef CONFIG_PROC_SPOOF_CMDLINE
#include <linux/ctype.h>
#include <linux/string.h>
#include <asm/setup.h>
#endif

#ifdef CONFIG_KSU_SUSFS_SPOOF_CMDLINE_OR_BOOTCONFIG
extern int susfs_spoof_cmdline_or_bootconfig(struct seq_file *m);
#endif

#ifdef CONFIG_PROC_SPOOF_CMDLINE
static char proc_cmdline_buf[COMMAND_LINE_SIZE];

struct cmdline_spoof_entry {
	const char *key;
	const char *val;
};

static const struct cmdline_spoof_entry cmdline_spoof_entries[] __initconst = {
	{ "androidboot.verifiedbootstate=", "green" },
	{ "androidboot.warranty_bit=", "0" },
	{ "androidboot.flash.locked=", "1" },
	{ "androidboot.vbmeta.device_state=", "locked" },
};

/*
 * Locate `key` only at start-of-string or after whitespace so substrings
 * inside unrelated parameter values cannot be matched accidentally.
 */
static char *__init cmdline_find_arg(char *start, const char *buf_base,
				     const char *key)
{
	char *pos = start;

	while ((pos = strstr(pos, key)) != NULL) {
		if (pos == buf_base || isspace((unsigned char)pos[-1]))
			return pos;
		pos++;
	}
	return NULL;
}

/*
 * Replace existing `key=...` tokens or append `key=val` in the /proc/cmdline
 * buffer while leaving boot_command_line and saved_command_line intact for
 * early kernel __setup() handlers.
 */
static void __init cmdline_set_arg(char *buf, size_t buf_size,
				   const char *key, const char *val)
{
	size_t key_len = strlen(key);
	size_t new_val_len = strlen(val);
	size_t buf_len;
	size_t need_space;
	char *search = buf;
	char *match;
	bool found = false;

	while ((match = cmdline_find_arg(search, buf, key)) != NULL) {
		char *val_start = match + key_len;
		char *val_end = val_start;
		size_t old_val_len;
		size_t tail_len;

		found = true;
		while (*val_end && !isspace((unsigned char)*val_end))
			val_end++;

		old_val_len = (size_t)(val_end - val_start);
		buf_len = strlen(buf);
		if (buf_len - old_val_len + new_val_len >= buf_size)
			return;

		tail_len = strlen(val_end);
		memmove(val_start + new_val_len, val_end, tail_len + 1);
		memcpy(val_start, val, new_val_len);
		search = val_start + new_val_len;
	}

	if (found)
		return;

	buf_len = strlen(buf);
	need_space = (buf_len > 0 && !isspace((unsigned char)buf[buf_len - 1])) ? 1 : 0;
	if (buf_len + need_space + key_len + new_val_len >= buf_size)
		return;

	if (need_space)
		buf[buf_len++] = ' ';
	memcpy(buf + buf_len, key, key_len);
	buf_len += key_len;
	memcpy(buf + buf_len, val, new_val_len);
	buf[buf_len + new_val_len] = '\0';
}

static void __init proc_cmdline_spoof_init(void)
{
	size_t i;

	if (saved_command_line)
		strlcpy(proc_cmdline_buf, saved_command_line,
			sizeof(proc_cmdline_buf));
	else
		proc_cmdline_buf[0] = '\0';

	for (i = 0; i < ARRAY_SIZE(cmdline_spoof_entries); i++)
		cmdline_set_arg(proc_cmdline_buf, sizeof(proc_cmdline_buf),
				cmdline_spoof_entries[i].key,
				cmdline_spoof_entries[i].val);
}
#endif

static int cmdline_proc_show(struct seq_file *m, void *v)
{
#ifdef CONFIG_KSU_SUSFS_SPOOF_CMDLINE_OR_BOOTCONFIG
	if (!susfs_spoof_cmdline_or_bootconfig(m)) {
		seq_putc(m, '\n');
		return 0;
	}
#endif
#ifdef CONFIG_PROC_SPOOF_CMDLINE
	seq_puts(m, proc_cmdline_buf);
#else
	seq_puts(m, saved_command_line);
#endif
	seq_putc(m, '\n');
	return 0;
}

static int cmdline_proc_open(struct inode *inode, struct file *file)
{
	return single_open(file, cmdline_proc_show, NULL);
}

static const struct file_operations cmdline_proc_fops = {
	.open		= cmdline_proc_open,
	.read		= seq_read,
	.llseek		= seq_lseek,
	.release	= single_release,
};

static int __init proc_cmdline_init(void)
{
#ifdef CONFIG_PROC_SPOOF_CMDLINE
	proc_cmdline_spoof_init();
#endif
	proc_create("cmdline", 0, NULL, &cmdline_proc_fops);
	return 0;
}
fs_initcall(proc_cmdline_init);
