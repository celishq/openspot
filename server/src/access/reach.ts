/** How an action of a spot was reached: the id of the call, the action, and the spot that called it when it wasn't the person. */
export type Reach = { call: string; action: string; through?: string }
