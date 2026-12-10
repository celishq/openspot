Reads the RSS and Atom feeds you add, newest first.

- **Read an item.** Press Return to open its link in your browser. `⌘P` shows its start beside the list.
- **Add a feed.** Choose Add feed, or press Tab on a link and choose Add RSS feed. It takes only a link to an RSS or Atom feed.

**Settings:** Feeds.

It fetches each feed with `curl` over the network, at most every 30 minutes and only while you look at the list. It writes nothing but its cache.
