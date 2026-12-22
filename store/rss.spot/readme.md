Brings the posts of the RSS and Atom feeds you add into one list, newest first.

- **Read a post.** To open it in your browser, press Return. `⌘P` previews it beside the list. A dot marks each unread post, and the card counts them.
- **Mark all as read.** To clear the count, press `⌘⏎`.
- **Add a feed.** To follow one, press `⌘N` and paste its link, or press Tab on a link and choose Add RSS feed. It takes only a link to an RSS or Atom feed.

A post shows its date when its feed sends one. The others come last, in the order of their feed.

It fetches each feed with `curl` over the network when the panel opens, at most every 30 minutes. It keeps the posts in its cache, and the links you've read in its data folder.
