# Termos

Termos is a macOS terminal with a built-in file browser and code editor.

The main window is an ordinary terminal. When you need to look at or change a file, you open the file browser, which shows the terminal's current working directory. Click a file and it opens in an editor in place of the terminal. Several terminals can run side by side, and each one keeps its own open files.

![Terminal](screenshots/Termos1.png)

![Editor](screenshots/Termos2.png)

![File search](screenshots/Termos3.png)

![Code search](screenshots/Termos4.png)

![Review changes](screenshots/Termos5.png)

## Features

### Terminals
- Multiple terminals, listed in a sidebar on the left. Each runs your login shell (`$SHELL`, started as a login shell like Terminal.app does).
- Terminals keep running in the background, with their scrollback, while you work in another one.
- Each terminal keeps 10,000 lines of scrollback.
- A new terminal opens in the working directory of the current one.
- Import Terminal Layout… loads a YAML file with named terminals, optional starting directories, and commands; each command gets its own horizontal pane and is typed at the shell prompt without being run. `dir` supports `~` and relative paths.
- Click the name of the active terminal (or use Rename Terminal in its context menu) to rename it. An empty name brings back the title set by the shell.
- <kbd>⌘H</kbd> splits the terminal into up to four horizontal panes, each with its own shell. Repeat it to add another pane; new shells start in the working directory of the focused pane. Click a pane to focus it; the file browser, go to file and search in files follow the focused pane. Hide Termos stays in the Termos menu, without a shortcut.
- <kbd>⌘</kbd>-click a file path in the output, such as `Sources/App.swift:12:5` from a compiler, `rg -n`, `git diff` or a stack trace, to open the file in the editor at that line and column. Relative paths are resolved against the working directory of the clicked pane. Holding <kbd>⌘</kbd> underlines the path under the pointer. Folders and files the editor can't open (binary, larger than 10 MB) open in their default app, and web links in the browser.
- Typing `exit` in the shell closes its pane, or its terminal when it is not split. Closing the last terminal quits the app.
- Closing a terminal with <kbd>⌘W</kbd> or Close Terminal in its context menu asks first. `exit` closes it without asking.
- Terminal layouts use this YAML shape:

```yaml
- name: Test
  dir: ~/Projects/Termos
  commands:
    - ls -las
    - bundle exec karafka
- name: Kaboom
  commands:
    - htop
```

### File browser
- Hidden by default. Toggle it with <kbd>⌘B</kbd>. Each terminal shows or hides its own file browser.
- Shows the working directory of the active terminal, read straight from the shell process, so it works with any shell and needs no shell configuration.
- While visible, it follows `cd` in the terminal.
- Updates live when files are created, deleted or renamed on disk.
- Remembers which folders were expanded for each directory.
- Hides `.git`, `node_modules` and `.DS_Store`.
- Keyboard: arrows to move, <kbd>Return</kbd> to open a file or expand a folder, <kbd>Esc</kbd> to close.

### Editor
- Opens in place of the terminal. The terminal keeps running behind it.
- Syntax highlighting (tree-sitter) with Xcode-like light and dark themes. ERB templates (`*.html.erb`, `*.js.erb`, …) get the Ruby in their tags highlighted on top of the template's language.
- Long lines do not wrap; scroll sideways to see them.
- Indents with two spaces: <kbd>Tab</kbd> and the automatic indentation after <kbd>Return</kbd> insert spaces, not tab characters.
- Tabs for open files. A dot on a tab marks unsaved changes.
- A status bar at the bottom shows the file's path relative to the terminal's working directory (or the full path, with `~`, for files outside it). Click the file icon to copy the path.
- <kbd>⌘N</kbd> opens a new, untitled file. The first save asks where to put it, starting in the terminal's working directory; syntax highlighting follows the chosen file name.
- Undo history and cursor position are kept per file when switching tabs.
- Saving removes spaces and tabs at the ends of lines, except in Markdown files, where two trailing spaces mean a line break. <kbd>⌘Z</kbd> brings them back in one step.
- Detects changes made on disk, for example from the terminal. Unchanged files reload silently; if you have unsaved edits, Termos asks first.
- Asks before discarding unsaved changes when closing a file or terminal, and when quitting.
- Refuses binary files and files larger than 10 MB.
- Find in file (<kbd>⌘F</kbd>), provided by the editor component.
- <kbd>⌘M</kbd> switches a Markdown file between the editor and a rendered preview (GitHub-flavored: tables, task lists, strikethrough, footnotes). Links to other files open them in the editor, web links in the browser. Minimize stays in the Window menu, without a shortcut.

### Go to file
- <kbd>⌘P</kbd> opens a fuzzy finder for the active terminal's working directory. It works in the terminal and in the editor; the chosen file opens in the editor.
- In a git repository it lists files with `git ls-files`, so `.gitignore` is respected. Elsewhere it walks the directory with the file browser's filters.
- Ranking favours matches in the file name, at word boundaries and in consecutive characters.

### Search in files
- <kbd>⌘E</kbd> searches the contents of the files in the active terminal's working directory, like `ag` or `rg`. It works in the terminal and in the editor.
- It searches the same files as go to file: in a git repository `.gitignore` is respected. Binary files and files larger than 10 MB are skipped.
- The query is plain text, not a regular expression. Case is ignored unless the query has an uppercase letter.
- Matching lines are listed grouped by file, with the matches highlighted; at most 50 lines per file and 500 in total are shown. A file with more matching lines shows how many were left out.
- The search starts with the text selected in the editor, otherwise with the last query.
- The chosen line opens in the editor, with the match selected and scrolled into view.

### Review changes
- <kbd>⌘R</kbd> shows the git changes of the active terminal's repository: the changed, new and deleted files in place of the file browser, and the diff of the selected file in place of the terminal or editor.
- Files are listed in two groups, staged and unstaged, and the list updates live, also after `git` commands run in the terminal.
- Select lines in the diff with a click, <kbd>⇧</kbd>-click or by dragging; clicking a hunk's `@@` header selects the whole hunk. Right-click to stage, unstage or discard the selected lines or the hunk.
- Whole files are staged, unstaged or discarded with the buttons above the diff or from the file's context menu. Discarding asks first; a discarded new file goes to the Trash.
- Double-click a file to open it in the editor. <kbd>Esc</kbd> or <kbd>⌘R</kbd> closes review mode.

## Keyboard shortcuts

### Terminals
| Shortcut | Action |
| --- | --- |
| <kbd>⌘T</kbd> | New terminal |
| <kbd>⌘H</kbd> | Add a horizontal pane, up to four panes |
| <kbd>⌘W</kbd> | Close review mode or the open file in the editor, otherwise the focused pane of a split terminal, otherwise the terminal |
| <kbd>⌘[</kbd> | Previous terminal |
| <kbd>⌘]</kbd> | Next terminal |

### Files and editor
| Shortcut | Action |
| --- | --- |
| <kbd>⌘B</kbd> | Show or hide the file browser of the active terminal |
| <kbd>⌘N</kbd> | New file |
| <kbd>⌘P</kbd> | Go to file |
| <kbd>⌘E</kbd> | Search in files |
| <kbd>⌘`</kbd> | Switch between the terminal and the editor |
| <kbd>⌘R</kbd> | Review git changes |
| <kbd>⌘S</kbd> | Save the file |
| <kbd>⌘F</kbd> | Find in file |
| <kbd>⌘M</kbd> | Switch a Markdown file between the editor and the preview |
| <kbd>⌘[</kbd> / <kbd>⌘]</kbd> | Shift the selected lines left / right |
| <kbd>Esc</kbd> | Go back to the terminal |

### Go to file and search in files
| Shortcut | Action |
| --- | --- |
| <kbd>↑</kbd> / <kbd>↓</kbd> | Move through results |
| <kbd>Return</kbd> | Open the selected file or line |
| <kbd>Esc</kbd> | Close |

## Building

Requirements: macOS 14 or later to run. Building needs Xcode 26 or later
(Swift 6.2), because SwiftTerm and swift-collections require Swift tools 6.2.

```sh
swift run                  # build and run from the command line
scripts/bundle.sh          # build build/Termos.app (release, arm64)
scripts/bundle.sh debug    # build build/Termos.app (debug, this Mac only)
open build/Termos.app
```

Release builds are for Apple silicon only. `bundle.sh` signs ad-hoc, which is enough on the Mac that built it. To run Termos on other Macs, build a signed and notarized zip with a Developer ID Application certificate:

```sh
xcrun notarytool store-credentials termos --apple-id you@example.com --team-id TEAMID   # once
TERMOS_SIGN_IDENTITY="Developer ID Application: Name (TEAMID)" scripts/release.sh
```

This produces `build/Termos.zip`, which opens without Gatekeeper warnings on macOS 14 or later.

### Releases

Pushing a version tag builds, signs and notarizes Termos on GitHub Actions and publishes `Termos-<version>.zip` as a GitHub release:

```sh
git tag v0.2.0 && git push origin v0.2.0
```

Before tagging, move the entries under *Unreleased* in `CHANGELOG.md` to a section for the new version.

The workflow (`.github/workflows/release.yml`) lists the repository secrets it needs.

You can also open `Package.swift` in Xcode.

The app icon is drawn by a script. To regenerate `Sources/Termos/Resources/AppIcon.icns` after changing it:

```sh
swift scripts/make-icon.swift
```

## Built with

- [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm): terminal emulation
- [CodeEditSourceEditor](https://github.com/CodeEditApp/CodeEditSourceEditor) and [CodeEditTextView](https://github.com/CodeEditApp/CodeEditTextView): the editor, including multiple selections. CodeEditTextView is included in `Vendor/` with a fix for horizontal scrolling.
- [CodeEditLanguages](https://github.com/CodeEditApp/CodeEditLanguages): tree-sitter grammars for syntax highlighting

## Project layout

| Path | Contents |
| --- | --- |
| `Sources/Termos/` | The app: state (`AppState`), terminals, file browser, editor, go to file, search in files |
| `Sources/Termos/Resources/` | App icon |
| `Vendor/CodeEditTextView/` | Patched copy of CodeEditTextView (see its README) |
| `scripts/bundle.sh` | Builds `build/Termos.app` |
| `scripts/release.sh` | Builds a signed, notarized `build/Termos.zip` |
| `.github/workflows/release.yml` | Publishes a GitHub release for each `v*` tag |
| `scripts/make-icon.swift` | Draws the app icon |
| `CHANGELOG.md` | Notable changes in each version |
