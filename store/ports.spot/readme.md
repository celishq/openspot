Shows which server holds each port of your Mac, by project, and frees the port you need.

- **Find a port.** To see what holds port 3000, type `:3000` in the panel. To list every port, type `:`.
- **Open a server.** To open its page in your browser, press Return. For a database, Return copies its address.
- **Stop a server.** To free its port, press `⌘⌫`.
- **Look closer.** To see its command, folder, memory and what started it, press `⌘P`.
- **See the ports of macOS.** To list them too, turn on Show macOS ports in Settings. To find one without it, type its whole number, such as `:5000`.
- **See git branches.** To show the branch of each project, choose the folder of your projects in Settings.

It reads your processes, their folders and your Docker containers when it opens and when you type a port. It reads git branches only in the folder you choose. It sends nothing over the network.
