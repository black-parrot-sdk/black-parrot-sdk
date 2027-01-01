/*
 * Copyright (c) 2026 University of Washington
 * SPDX-License-Identifier: Apache-2.0
 */

/*
 * Checks the BlackParrot port: threads that share the FPU take turns through
 * a mutex, sleeping on the machine timer in between. Then it powers off,
 * which passes. A failed check is a fatal error, which fails.
 */

#include <zephyr/kernel.h>
#include <zephyr/sys/poweroff.h>
#include <zephyr/sys/printk.h>

#define THREADS 3
#define ROUNDS  4

K_MUTEX_DEFINE(lock);
K_SEM_DEFINE(done, 0, THREADS);
K_THREAD_STACK_ARRAY_DEFINE(stacks, THREADS, 2048);
static struct k_thread threads[THREADS];
static int turns;

static void worker(void *p1, void *p2, void *p3)
{
	int id = POINTER_TO_INT(p1);
	volatile double sum = id;

	for (int i = 0; i < ROUNDS; i++) {
		k_mutex_lock(&lock, K_FOREVER);
		turns++;
		printk("thread %d, round %d\n", id, i);
		k_mutex_unlock(&lock);
		sum += 0.5;
		k_msleep(1 + id);
	}
	if (sum == id + ROUNDS * 0.5) {
		k_sem_give(&done);
	}
}

int main(void)
{
	int64_t start = k_uptime_get();

	printk("Hello from Zephyr on %s\n", CONFIG_BOARD_TARGET);

	for (int i = 0; i < THREADS; i++) {
		k_thread_create(&threads[i], stacks[i], K_THREAD_STACK_SIZEOF(stacks[i]), worker,
				INT_TO_POINTER(i), NULL, NULL, K_PRIO_PREEMPT(1), K_FP_REGS,
				K_NO_WAIT);
	}
	for (int i = 0; i < THREADS; i++) {
		__ASSERT_NO_MSG(k_sem_take(&done, K_SECONDS(10)) == 0);
	}
	__ASSERT_NO_MSG(turns == THREADS * ROUNDS);
	__ASSERT_NO_MSG(k_uptime_get() - start >= ROUNDS * THREADS);

	printk("%d turns in %d ms\n", turns, (int)(k_uptime_get() - start));
	sys_poweroff();
}
