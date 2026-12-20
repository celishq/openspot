Shows what a coding agent or a script asks or tells you, first on your panel, and takes no room while nothing waits.

Return presses the main button of the shown alert and `⌫` the other one, or Dismiss on an alert that only tells. `←` and `→` step through the alerts, and the hint says the time left and who sent the alert. A button of an alert with fields opens a form, and Save answers with them.

A program on your Mac sends an alert with `openspot spot run alerts send title=…`, and reads your answer with `openspot spot run alerts answer id=…`. A spot that binds Alerts runs `alerts.send`.

Its sheet lists every alert that waits, and says what to try when none does. While the card is off your panel, a notification shows each alert that arrives. The Timeline keeps each alert and how it ended.

Its Settings list the senders of your account, which send alerts from anywhere, such as a server or a CI job. `+` names one and shows its `curl` command once, with its token, and Copy Command copies it. `−` or `⌘⌫` revokes a sender. Alerts reads their alerts from api.openspot.sh when you open the panel, and each minute while it's open, and sends your answers there.
