/** Waits for `work`, but no longer than `ms` milliseconds. */
export const soon = (work: Promise<unknown>, ms: number) => Promise.race([work, new Promise((resolve) => setTimeout(resolve, ms))])
