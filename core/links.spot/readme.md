Keeps your links and opens the one you need. Type a service, such as Stripe, or any word of a link in the search to find it. In the sheet, `⌘1` to `⌘9` open the first nine; hold `⌘` to see their numbers. To read the whole description and address of a link, press `⌘P`.

To save the page you read, press Tab in the panel over your browser, and pick Add to Links. The link gets the name of its service and page, and the page's own description under it. A page you saved before stays one link. To change the words or the folder, press `⌘E`.

To make one link open many pages, put a gap in its address, such as `https://github.com/search?q={query}`. Return then asks for the query. To skip the form, type it after the link's name or alias, such as `github openspot`, or select text in an app, press Tab in the panel and pick Open with a Link…. `{date}` and `{clipboard}` fill themselves. Google and GitHub start that way.

To make a search you saved ask each time, such as `https://example.com/?q=cats`, press `⌘K` on it and pick Ask for the Search Each Time.

To bring your bookmarks from a browser, ask your coding agent to import them, or run `openspot spot run links import links=<JSON>` in a script. The JSON is a list, such as `[{"url": "https://stripe.com", "title": "Stripe", "folder": "Work"}]`. Each folder becomes a group, in the same order, and a page you saved before stays as it is. To add one link, run `openspot spot run links add url=<link> folder=<folder>`.

To put the links in your own order, drag a row, or press `⌘↑` or `⌘↓`. A link you move into a folder joins it.

To see the links you saved or opened last at the top, change Sort by in its Settings.

It goes online only to read the page of a web link you add or import, for its title, description and icon. A page that asks to sign in tells it nothing, so save such a page from your browser. It reads the clipboard only when you open or copy a link with `{clipboard}`.
