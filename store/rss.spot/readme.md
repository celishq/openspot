Reads the RSS and Atom feeds you add, newest first, and opens an item's link in your browser. `⌘P` shows the start of an item beside the list.

Add a feed with Add feed, from the Feeds list in its Settings, or from a link with Add RSS feed. It takes only a link to an RSS or Atom feed.

It fetches each feed with `curl`, at most every 30 minutes and only while you look at the list. It writes nothing but its cache.
