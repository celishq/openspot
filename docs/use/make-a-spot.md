# Make a spot with your agent

You describe a tool, and your coding agent builds it. The tool shows on your panel as a spot.

## Make a new spot

1. Press `⌘N` in the panel.
2. Describe what you want, such as "Show my open pull requests, and open one when I press it".
3. Under Agent, choose your coding agent, such as Claude Code or Codex. Under Runs in, choose where it works.
4. Press Build (`⌘` Return).

When it runs in Openspot, the sheet shows each step, and you can close the panel meanwhile. When it runs in a terminal or another
app, you go on with the agent there.

> **Important**
> In Openspot, the agent changes files in your spots folder and runs commands without asking you first. It works with your own
> agent account, so it can cost money. To work with it yourself, choose a terminal under Runs in.

If you see no Agent, your Mac has none that Openspot knows. Press Copy prompt, and paste it into the agent you use. To name an
agent of your own, type its command in Your agent, in the Settings of New spot.

## Ask from your agent

To make and change spots from any session of your agent, turn on Let your agents make and change spots in Settings › Agents & Terminal. Then ask for
what you want, such as "Make a spot that shows my open pull requests", in any folder.

It adds a skill for Claude Code, Codex, opencode, Pi and Gemini CLI. Claude Code and Codex then write to your spots
folder without asking, and Openspot checks each change for them. For Codex, Openspot adds that folder to `~/.codex/config.toml`, and
takes it out when you turn this off.

> **Important**
> Openspot runs what your agent writes there, in the [sandbox](../reference/sandbox.md) of a spot. Turn this on only for agents you trust.

## Change a spot

To change a spot of yours, choose Edit in the `⌘K` menu of its card, describe the change, and press Build. If the spot failed,
the agent also gets its last calls.

To change a spot that comes with Openspot, make one of your own instead.

## Build it yourself

[Your first spot](../first-spot.md) shows what an agent writes: two short text files.
