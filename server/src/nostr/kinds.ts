/** An event of an Openspot account chain. */
export const ACCOUNT = 3060

/** A NIP-42 client authentication. */
export const CLIENT_AUTH = 22242

/** A NIP-59 seal: a message locked for its reader and signed by its sender. */
export const SEAL = 13

/** A NIP-17 message, which is never signed itself. */
export const MESSAGE = 14

/** A NIP-59 gift wrap: a seal locked for its reader and signed by a key made for it. */
export const GIFT = 1059

/** A NIP-09 deletion of events by their author, or of a gift by its reader. */
export const DELETION = 5

/** A NIP-62 request that a relay forget all of a key. */
export const VANISH = 62

/** A NIP-78 record of an app, as the card of a channel. */
export const RECORD = 30078
