// SPDX-License-Identifier: GPL-2.0
/*
 * Timer events oriented CPU idle governor (backported to 4.14 for Exynos 9610)
 *
 * Copyright (C) 2018 - 2021 Intel Corporation
 * Author: Rafael J. Wysocki <rafael.j.wysocki@intel.com>
 */

#include <linux/cpu.h>
#include <linux/cpuidle.h>
#include <linux/jiffies.h>
#include <linux/kernel.h>
#include <linux/pm_qos.h>
#include <linux/sched/clock.h>
#include <linux/tick.h>

#define PULSE		1024
#define DECAY_SHIFT	3
#define NR_RECENT	9

struct teo_bin {
	unsigned int intercepts;
	unsigned int hits;
	unsigned int recent;
};

struct teo_cpu {
	s64 time_span_ns;
	s64 sleep_length_ns;
	struct teo_bin state_bins[CPUIDLE_STATE_MAX];
	unsigned int total;
	int last_state_idx;
	int next_recent_idx;
	int recent_idx[NR_RECENT];
};

static DEFINE_PER_CPU(struct teo_cpu, teo_cpus);

static inline s64 teo_state_residency_ns(struct cpuidle_state *s)
{
	return (s64)s->target_residency * NSEC_PER_USEC;
}

static inline s64 teo_state_latency_ns(struct cpuidle_state *s)
{
	return (s64)s->exit_latency * NSEC_PER_USEC;
}

static inline bool teo_state_disabled(struct cpuidle_driver *drv,
				      struct cpuidle_device *dev, int idx)
{
	return drv->states[idx].disabled || dev->states_usage[idx].disable;
}

static s64 teo_latency_req_ns(unsigned int cpu)
{
	struct device *device = get_cpu_device(cpu);
	int latency_req = pm_qos_request(PM_QOS_CPU_DMA_LATENCY);

	if (device) {
		int resume_latency = dev_pm_qos_raw_read_value(device);

		if (resume_latency && resume_latency < latency_req)
			latency_req = resume_latency;
	}

	return (s64)latency_req * NSEC_PER_USEC;
}

static void teo_update(struct cpuidle_driver *drv, struct cpuidle_device *dev)
{
	struct teo_cpu *cpu_data = per_cpu_ptr(&teo_cpus, dev->cpu);
	int i, idx_timer = 0, idx_duration = 0;
	u64 measured_ns;

	if (cpu_data->time_span_ns >= cpu_data->sleep_length_ns) {
		measured_ns = U64_MAX;
	} else {
		u64 lat_ns = teo_state_latency_ns(&drv->states[cpu_data->last_state_idx]);

		measured_ns = (u64)cpuidle_get_last_residency(dev) * NSEC_PER_USEC;
		if (measured_ns >= lat_ns)
			measured_ns -= lat_ns / 2;
		else
			measured_ns /= 2;
	}

	cpu_data->total = 0;

	for (i = 0; i < drv->state_count; i++) {
		s64 target_residency_ns = teo_state_residency_ns(&drv->states[i]);
		struct teo_bin *bin = &cpu_data->state_bins[i];

		bin->hits -= bin->hits >> DECAY_SHIFT;
		bin->intercepts -= bin->intercepts >> DECAY_SHIFT;

		cpu_data->total += bin->hits + bin->intercepts;

		if (target_residency_ns <= cpu_data->sleep_length_ns) {
			idx_timer = i;
			if (target_residency_ns <= measured_ns)
				idx_duration = i;
		}
	}

	i = cpu_data->next_recent_idx++;
	if (cpu_data->next_recent_idx >= NR_RECENT)
		cpu_data->next_recent_idx = 0;

	if (cpu_data->recent_idx[i] >= 0)
		cpu_data->state_bins[cpu_data->recent_idx[i]].recent--;

	if (idx_timer == idx_duration) {
		cpu_data->state_bins[idx_timer].hits += PULSE;
		cpu_data->recent_idx[i] = -1;
	} else {
		cpu_data->state_bins[idx_duration].intercepts += PULSE;
		cpu_data->state_bins[idx_duration].recent++;
		cpu_data->recent_idx[i] = idx_duration;
	}

	cpu_data->total += PULSE;
}

static bool teo_time_ok(s64 interval_ns)
{
	return !tick_nohz_tick_stopped() || interval_ns >= TICK_NSEC;
}

static s64 teo_middle_of_bin(int idx, struct cpuidle_driver *drv)
{
	return (teo_state_residency_ns(&drv->states[idx]) +
		teo_state_residency_ns(&drv->states[idx + 1])) / 2;
}

static int teo_find_shallower_state(struct cpuidle_driver *drv,
				    struct cpuidle_device *dev, int state_idx,
				    s64 duration_ns)
{
	int i;

	for (i = state_idx - 1; i >= 0; i--) {
		if (teo_state_disabled(drv, dev, i))
			continue;

		state_idx = i;
		if (teo_state_residency_ns(&drv->states[i]) <= duration_ns)
			break;
	}
	return state_idx;
}

static int teo_select(struct cpuidle_driver *drv, struct cpuidle_device *dev,
		      bool *stop_tick)
{
	struct teo_cpu *cpu_data = per_cpu_ptr(&teo_cpus, dev->cpu);
	s64 latency_req = teo_latency_req_ns(dev->cpu);
	unsigned int idx_intercept_sum = 0;
	unsigned int intercept_sum = 0;
	unsigned int idx_recent_sum = 0;
	unsigned int recent_sum = 0;
	unsigned int idx_hit_sum = 0;
	unsigned int hit_sum = 0;
	int constraint_idx = 0;
	int idx0 = 0, idx = -1;
	bool alt_intercepts, alt_recent;
	ktime_t delta_tick;
	s64 duration_ns, delta_tick_ns;
	int i;

	if (cpu_data->last_state_idx >= 0) {
		teo_update(drv, dev);
		cpu_data->last_state_idx = -1;
	}

	cpu_data->time_span_ns = local_clock();

	duration_ns = ktime_to_ns(tick_nohz_get_sleep_length(&delta_tick));
	delta_tick_ns = ktime_to_ns(delta_tick);
	cpu_data->sleep_length_ns = duration_ns;

	if (drv->state_count < 2) {
		idx = 0;
		goto end;
	}
	if (!teo_state_disabled(drv, dev, 0)) {
		idx = 0;
		if (teo_state_residency_ns(&drv->states[1]) > duration_ns)
			goto end;
	}

	for (i = 1; i < drv->state_count; i++) {
		struct teo_bin *prev_bin = &cpu_data->state_bins[i - 1];
		struct cpuidle_state *s = &drv->states[i];

		intercept_sum += prev_bin->intercepts;
		hit_sum += prev_bin->hits;
		recent_sum += prev_bin->recent;

		if (teo_state_disabled(drv, dev, i))
			continue;

		if (idx < 0) {
			idx = i;
			idx0 = i;
		}

		if (teo_state_residency_ns(s) > duration_ns)
			break;

		idx = i;

		if (teo_state_latency_ns(s) <= latency_req)
			constraint_idx = i;

		idx_intercept_sum = intercept_sum;
		idx_hit_sum = hit_sum;
		idx_recent_sum = recent_sum;
	}

	if (idx < 0) {
		idx = 0;
		goto end;
	} else if (idx == idx0) {
		goto end;
	}

	alt_intercepts = 2 * idx_intercept_sum > cpu_data->total - idx_hit_sum;
	alt_recent = idx_recent_sum > NR_RECENT / 2;
	if (alt_recent || alt_intercepts) {
		s64 first_suitable_span_ns = duration_ns;
		int first_suitable_idx = idx;

		intercept_sum = 0;
		recent_sum = 0;

		for (i = idx - 1; i >= 0; i--) {
			struct teo_bin *bin = &cpu_data->state_bins[i];
			s64 span_ns;

			intercept_sum += bin->intercepts;
			recent_sum += bin->recent;

			span_ns = teo_middle_of_bin(i, drv);

			if ((!alt_recent || 2 * recent_sum > idx_recent_sum) &&
			    (!alt_intercepts ||
			     2 * intercept_sum > idx_intercept_sum)) {
				if (teo_time_ok(span_ns) &&
				    !teo_state_disabled(drv, dev, i)) {
					idx = i;
					duration_ns = span_ns;
				} else {
					idx = first_suitable_idx;
					duration_ns = first_suitable_span_ns;
				}
				break;
			}

			if (teo_state_disabled(drv, dev, i))
				continue;

			if (!teo_time_ok(span_ns)) {
				if (first_suitable_idx != idx)
					continue;

				break;
			}

			first_suitable_span_ns = span_ns;
			first_suitable_idx = i;
		}
	}

	if (idx > constraint_idx)
		idx = constraint_idx;

end:
	if (((drv->states[idx].flags & CPUIDLE_FLAG_POLLING) ||
	    duration_ns < TICK_NSEC) && !tick_nohz_tick_stopped()) {
		*stop_tick = false;

		if (idx > idx0 &&
		    teo_state_residency_ns(&drv->states[idx]) > delta_tick_ns)
			idx = teo_find_shallower_state(drv, dev, idx, delta_tick_ns);
	}

	return idx;
}

static void teo_reflect(struct cpuidle_device *dev, int state)
{
	struct teo_cpu *cpu_data = per_cpu_ptr(&teo_cpus, dev->cpu);

	cpu_data->last_state_idx = state;
	if (tick_nohz_idle_got_tick() && cpu_data->sleep_length_ns > TICK_NSEC)
		cpu_data->time_span_ns = cpu_data->sleep_length_ns;
	else
		cpu_data->time_span_ns = local_clock() - cpu_data->time_span_ns;
}

static int teo_enable_device(struct cpuidle_driver *drv,
			     struct cpuidle_device *dev)
{
	struct teo_cpu *cpu_data = per_cpu_ptr(&teo_cpus, dev->cpu);
	int i;

	memset(cpu_data, 0, sizeof(*cpu_data));
	cpu_data->last_state_idx = -1;

	for (i = 0; i < NR_RECENT; i++)
		cpu_data->recent_idx[i] = -1;

	return 0;
}

static struct cpuidle_governor teo_governor = {
	.name =		"teo",
	.rating =	25,
	.enable =	teo_enable_device,
	.select =	teo_select,
	.reflect =	teo_reflect,
};

static int __init teo_governor_init(void)
{
	return cpuidle_register_governor(&teo_governor);
}

postcore_initcall(teo_governor_init);
