// SPDX-License-Identifier: GPL-2.0-only
/* training_beat: count periodic beats, to observe a module on the target. */
#include <linux/jiffies.h>
#include <linux/module.h>
#include <linux/workqueue.h>

static unsigned int interval = 10;
module_param(interval, uint, 0444);
MODULE_PARM_DESC(interval, "Seconds between two beats (default: 10)");

static unsigned int count;
module_param(count, uint, 0444);
MODULE_PARM_DESC(count, "Number of beats since the module was loaded");

static void beat_work(struct work_struct *work);
static DECLARE_DELAYED_WORK(beat, beat_work);

static void beat_work(struct work_struct *work)
{
	count++;
	schedule_delayed_work(&beat, interval * HZ);
}

static int __init training_beat_init(void)
{
	if (!interval)
		return -EINVAL;
	pr_info("training_beat: one beat every %u s\n", interval);
	schedule_delayed_work(&beat, interval * HZ);
	return 0;
}

static void __exit training_beat_exit(void)
{
	cancel_delayed_work_sync(&beat);
	pr_info("training_beat: stopped after %u beats\n", count);
}

module_init(training_beat_init);
module_exit(training_beat_exit);

MODULE_DESCRIPTION("Periodic beat counter for the course labs");
MODULE_LICENSE("GPL");
