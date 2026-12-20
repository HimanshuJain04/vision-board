# Vision Board

A small macOS app that keeps your goals and next year's shopping list on screen. It's a see-through panel that floats above other windows on every desktop Space, with a checkbox for each item.

## Build and install

```sh
./build.sh
```

This needs Xcode's command line tools (`swiftc`). The script compiles `VisionBoard.swift`, signs the app ad hoc, and installs it to `~/Applications/Vision Board.app`.

## Use

- Type in an "Add…" line and press Return to add an item. Click the circle to tick it off.
- Click an item's text to edit it. Hover over it and click × to delete it.
- The pin button turns "stay on top" on and off.
- The target icon in the menu bar can show the window, set "Keep on top" and "Open at login", or quit.

Your lists are saved to `~/Library/Application Support/VisionBoard/board.json`.
