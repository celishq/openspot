---
draft: true
---

# Use your team's spots in a browser

If your team runs a spot server, you can use its spots with no Mac and no app. You need its address, and a browser that keeps
passkeys, such as the latest Chrome, Edge or Safari.

## Join

1. Open the address of the server, such as `https://spots.example.com`, and choose I'm new here. If you see spots at once, choose the Sign In card first.
2. Type your name, choose Make a passkey, and confirm as you do to unlock your computer or your phone.
3. Choose Copy the line, and send the line to the person who runs the server.
4. When they have added you, choose I've been added.

The line holds no secret, so you can send it in a chat. There is no password. Your passkey is the only way in, so if you lose
it, join again and send the new line.

## Come back

Open the address, choose Sign in with a passkey, and confirm. The page asks again when you change something
more than 5 minutes later.

To leave, open Account, then choose Sign Out, or close the tab.

If the page shows a line to send, the server doesn't know this passkey. Choose Use another passkey if you have one, or send the
line to the person who runs the server.

## Check which key you use

Each passkey makes one key, and the server knows you by it. To see yours, open the Account card on your board.
It shows the name that the server knows you by, and the whole key.

The key is public, so you can compare it with the one beside your name in `server.toml`, or with the one that your other
device shows. If the two differ, you have two passkeys. Send the new key, so both go
[beside your name](../server/people-and-roles.md#name-a-person).

## Use a spot

Each spot is a card on your board. Choose one to open it, and press Esc to go back. Press an item to open it, and `…` to see what else it can do.

When a message offers Undo, nothing has happened yet. Choose Undo before its fill runs out, or press `⌘Z`, and nothing will.

In a form, press Ctrl and Return to save, or `⌘` Return on a Mac.

## Find a customer or an order

Type an email or an order number: the search is ready as soon as the board opens. A spot whose name matches shows its card, and
each thing that a spot found has a card of its own.

A ring marks the first result. Press Return to open it, or use the arrows to move the ring. Press Esc to come back to the results, and again for
the board.

A search asks only the spots that you can use. The server's log says that you searched a spot, but never what you typed.

## Use the keyboard

| Key                       | Does                                            |
| ------------------------- | ----------------------------------------------- |
| Any letter, or `/`        | Searches                                        |
| The arrows, and Return    | Move the ring to a card, a row or a button, and press it |
| `⌘K`, or Ctrl K           | Shows the actions of the card or the row. A right click opens them too, and on a phone a finger that rests on it |
| `⌘Z`, or Ctrl Z           | Takes back what a message offers to undo, or the last change of your board |
| `1` to `9`                | Selects that button of the open spot            |
| `⌘[` and `⌘]`, or Ctrl    | Go back or forward a page                       |
| `⌘` Return, or Ctrl Return | Presses the main button, or saves a form       |
| Esc                       | Goes back one step                              |
| `?`                       | Shows the keys                                  |

## Arrange your board

The board shows every spot that you can use. Choose Edit Board, the card with a pencil, to change how you see it:

- Drag a card to move it. On a phone, rest a finger on it first.
- Drag the corner of a card to change its size.
- Choose Hide to take a spot off the board, and Show to put it back.
- Choose Undo to take back a change, or Reset for the board that everyone starts with.

With a keyboard, you can hold `⌘`, or Ctrl on Windows, to move, resize and hide cards without Edit Board. In Edit Board, Shift and an arrow
moves the chosen card.

Edit Board, Wallpaper and Account are cards too, so you can move them, or hide them. Search for any of them by its name, or by what you want, such as
`hidden` or `sign out`.

Your browser keeps the board, so your phone and your computer each have their own. A new spot of the server shows on
it by itself.

## Choose a wallpaper

Choose Wallpaper, the card with a picture, then a color, a gradient or a photo. It shows at once, and None brings back the plain board.

- To use a color of your own, choose the tile with the dropper.
- To use a photo of your own, choose the tile with the plus, or drop the photo on the list. A new photo takes the place of the last one, and Remove Your Photo deletes it.

Your browser keeps the wallpaper and your photo for your passkey alone, and never sends the photo to the server. The page where you
sign in stays plain.

## Answer a request

Some actions wait for a second person, such as a large refund. If you can answer one, its spot shows Waiting.

1. Choose Waiting, and read what the person asks for.
2. Choose Approve. Or choose Reject…, and say why. The person who asked sees your reason.

You can't approve your own request. To take it back, open it and choose Withdraw.

## What works in a browser

The page shows a spot's card, lists, forms and buttons. It has no peek and no channels. A part that needs a Mac
says so.

## See also

- [Add spots from a server](remote-spots.md) puts the same spots on the panel of a Mac.
- [Run a spot server for your team](../server/start.md) sets up a server.
