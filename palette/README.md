# Palette

The Materia colours, for dark and light. Every colour has a name and one job.

- `palette.json`: the source. Each line has the name, its job (`use`) and its
  dark and light value.
- `palette.css`: the same colours as CSS variables, `--materia-<name>`. Dark is
  the default, and `data-theme="light"` on the root element switches to light.
  `build.py` makes this file, so never edit it by hand.

Nothing reads these files by itself. Each app, page or dashboard copies the
values it needs in its own pull request, so a change here changes nothing that
is running.

## Rules

- **Red is only for danger and faults**, and never in a chart. Amber is only for
  "not checked" and "read this first".
- **A state is always an icon, a word and a colour.** For some colour-blind
  people the state colours come close together.
- **Blue is for what you click**: links in text and tables, the main button, and
  switches that are on.
- **Violet is for where you are**: the current menu item, the selected row, the
  ring around a field and the active line in a diagram. Links inside a coloured
  box are violet too (`link-in-box`). Anywhere else a violet link looks as if it
  was already clicked.
- **A link keeps its colour after a click.**
- **Charts take `chart-1` to `chart-6` in that order**, and everything after that
  becomes `chart-other`. The same thing keeps the same colour in every chart on
  a page.
- **`brand` is only for the name beside the logo.**
- Colours that players know from the game, such as class and item quality, are
  not part of this.

## Change a colour

1. Change the value in `palette.json`.
2. Run `python3 palette/build.py`. It first checks the contrast of every pair
   that belongs together, in dark and light: 4.5 for text, and 3 for icons,
   edges and charts. If a pair is too low, it says which and writes nothing.
3. Commit both files. The Palette Check workflow runs the same check on the pull
   request.

The script does not check colour blindness. Look at a changed state or chart
colour in a simulator, for example the one in Chrome's developer tools.
