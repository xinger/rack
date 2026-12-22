<h1 align="center">
  <img src="docs/images/rack.png" width="88" alt=""><br>
  rack
</h1>

<p align="center">Run dev servers across Git worktrees from the macOS menu bar.</p>

<p align="center">
  <img src="docs/images/branches.png" width="49%" alt="Green light with studio-web and its feature/search worktree running">
  <img src="docs/images/logs.png" width="49%" alt="Yellow light with View Logs and Run in Terminal for a failed server">
</p>

## Get started

[**Download rack for macOS**](https://github.com/xinger/rack/releases/latest) · macOS 14+ · Apple Silicon & Intel

Open `rack.dmg`, drag **rack** to Applications, then launch it.

**⌥ Option-click** the menu bar icon → **Add Project…** → pick a folder and enter a command like `pnpm dev`.

**Click** to start or stop. **Hover** for worktrees and logs. **↗** opens the local URL.

**⌥ Option-click → Autorun → On** starts rack at login. Servers stay stopped until you start them.

rack checks for updates daily. **⌥ Option-click → Check for Updates…** to check now.

## Menu bar indicator

The top light shows the status of all projects and worktrees.

| Light | Meaning |
| --- | --- |
| ⚫ Black or ⚪ white | All stopped. The light matches the icon. |
| 🟢 Green | Running without errors. |
| 🟡 Yellow | Some servers are running, others failed. |
| 🔴 Red | One or more servers failed. None are running. |

Build from source with Apple Command Line Tools · `./build.sh && open rack.app`

[Local releases](docs/releases.md)
