Puts what the clipboard holds in the panel's field: files as files, a link as a link, a picture as an image file, and anything else as text. It skips a password that a password manager copied. Copy something, open the panel, press Tab, and pick a spot that takes it.

It reads the clipboard for the field only when the panel opens. Each of the four copies before it that the timeline kept follows as a chip of its own, so Tab reaches an earlier copy too.

It also keeps each copy in the timeline, in its kind, for as long as Keep for in the Settings of Timeline says, 30 days by default, with a copy of a picture and of a file of up to 25 MB. Turn off Keep history in its Settings to keep nothing. `openspot timeline list --spot clipboard` prints what it kept.
