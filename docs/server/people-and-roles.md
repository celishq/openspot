---
draft: true
---

# Say who can run what

`server.toml` names the people of your server, and gives each role the spots it can run. Nothing is open until a role names
it.

Here Alice answers customers, and Maria leads the team:

```toml
[members]
alice = "<account ID>"
maria = ["<account ID>", "npub1…"]

[roles.support]
members = ["alice", "maria"]
can = ["hello", "refunds"]

[roles.lead]
members = ["maria"]
can = ["refunds.approve"]
```

A change counts from your next `npx wrangler deploy`. Keep the folder in a repository, so each change of who can do what has
a review and a history.

## Name a person

Give each person one name, and what they sign with:

- **On a Mac,** their account ID, the `id` that `openspot account show` prints. The person keeps their roles when they
  [replace a key](../use/account.md#replace-a-key-someone-copied), and the server refuses the old key once it has seen the
  new one.
- **In a browser,** the `npub` in the line they send you when they [join](../use/in-the-browser.md#join). It belongs to
  the address of your server. If the address changes, each of them joins again.

For someone who uses both, write a list, as for Maria. Never give one person two names, or they could
[approve their own request](approvals.md#say-who-approves).

## Give a role what it can run

| `can`             | Opens                                                        |
| ----------------- | ------------------------------------------------------------ |
| `refunds`         | Every word of the spot, but no approval.                     |
| `refunds.refund`  | One action of the spot. The spot shows, but its sheet doesn't. |
| `refunds.approve` | One action, and the list of what waits for its approval.     |
| `report.schedule`, `disputes.webhook` | [The automatic runs](by-itself.md#see-what-it-did) of the spot, and Run Now for its set times. |
| `*`               | Everything on the server, approvals and automatic runs too.  |
| `stripe.refund through refunds` | One action, only when the Refunds spot calls it. |

A person can have several roles, and gets what each one opens. A spot that no role of theirs names isn't in their list, and
answers as if it didn't exist.

A role says who can run an action, not with which values. Write a limit such as "up to $100" in
[the action itself](write-a-spot.md#refuse-a-call).

A spot that runs by itself is a member too, by a name such as `spot:report`. See [Say what it may do](by-itself.md#say-what-it-may-do).

## Keep an action behind a spot

When a spot [calls another](write-a-spot.md#call-another-spot-of-the-server), the person needs a role for both. Say `through`, so they
can't call the second one themselves:

```toml
[roles.support]
members = ["alice", "maria"]
can = ["refunds", "stripe.refund through refunds"]
```

Now Alice refunds only as Refunds lets her, with its limits and its approval. Stripe isn't in her list, and a call to it answers as if
it didn't exist. `through` works after a whole spot too, such as `stripe through refunds`, but it never lets a person approve.

A person who has both `stripe.refund` and the form with `through` can still call it directly, so check each of their roles.

## Open a spot to everyone

`anyone` is everyone who has the address, also with no account. It takes no `members`:

```toml
[roles.anyone]
can = ["feedback.send"]
```

## Remove a person

Take their name out of `[members]` and out of each role, then deploy. The build stops when a role still names them. A job they started
[fails at its next step](approvals.md#know-what-a-job-keeps).

## Know what roles don't cover

Roles guard your spots from people. They don't guard one spot from another: all the spots of a server run in one program, so
the code of one could read the secrets of the others. Review each spot before you deploy it.

## See also

- [server.toml](../reference/server-toml.md) lists every key.
- [Ask for approval](approvals.md) has a second person agree before an action runs.
