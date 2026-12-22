Shows what a coding agent or a script asks or tells you, first on your panel, and takes no room while nothing waits.

Return presses the main button of the shown alert and `⌫` the other one, or dismisses an alert that only tells. `←` and `→` step through the alerts, and the hint says the time left. On an alert with fields, Return opens its own page in the sheet. Fill in the fields there, and its main button answers with them.

A program on your Mac adds an alert with `openspot spot run alerts add title=…`. With buttons, the command waits for your answer and prints it. A spot that binds Alerts runs `alerts.add` and listens for `alerts.answered`.

Return on the card opens the page of the shown alert. After you answer there, the next one takes its place, and the last answer closes the sheet. When several wait, the sheet lists what asks you, then what tells you, each with its time. With none, it shows an example and the ways to send one. While the card is off your panel, a notification shows each alert that arrives. The Timeline keeps each alert and how it ended.

Its Settings list your channels, which take alerts from anywhere, such as a server or a CI job, and show on the Mac that made them. `+` names one and shows its `curl` command once, with its token, and Copy Command copies it. `−` or `⌘⌫` removes a channel. Alerts reads their alerts from api.openspot.sh when you open the panel, each minute while it's open, and every 15 minutes while one of them waits for your answer, and sends your answers there.
