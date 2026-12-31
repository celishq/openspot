/** The words that no person calls: a spot hears one at its set times, and one when a service calls its address. */
export const SCHEDULE = 'schedule'
export const WEBHOOK = 'webhook'
export const AUTOMATIC: readonly string[] = [SCHEDULE, WEBHOOK]

/** How a role names a spot as its member, and every spot. */
export const SPOT_MEMBER = 'spot:'
export const EVERY_SPOT = `${SPOT_MEMBER}*`
