# M_boxes

![fpm_gui snapshot](docs/images/fpm_screen.png)

A zero-dependency, pure Fortran 2008 (`ISO_10646` UCS-4) Object-Oriented
Text User Interface (TUI) widget framework and shell utility suite with
cross-platform POSIX and Windows 10/11 Virtual Terminal support.

## Features

* **8 Polymorphic Widgets**: `textbox_t`, `inputbox_t`, `button_t`,
  `checkbox_t`, `radiogroup_t`, `dropdown_t`, `textlog_t`, and
  `progressbar_t`, plus modal input panels (`M_keyboard`, `M_numpad`,
  `M_filepicker`, and `M_datepicker`).

* **7 Standalone Shell Utilities (`tui_*`)**: Ready-to-use CLI tools
  (`tui_calc`, `tui_kb`, `tui_date`, `tui_file`, `tui_log`, `tui_choose`,
  and `tui_confirm`) for interactive Bash/POSIX shell scripts.

* **Declarative ASCII/UTF-8 Form Blueprints**: Build complete interactive
  interfaces from plain text layouts via `screen%load_form(...)`.

* **Full UTF-8 Support**: Internal `ISO_10646` (`kind=4`) representation
  with standard-conforming `utf8_to_ucs4` and `ucs4_to_utf8` converters—no
  compiler-specific charset flags required.

* **Built-In `vi(1)` / `less(1)` Pager & `/` Search**: `textlog_t`
  widgets support line/half-page/full-page scrolling, `g`/`G`/`Home`/`End`,
  and case-insensitive `/` / `?` incremental search with yellow inverse
  match highlighting.

* **Flicker-Free Diff Rendering & ANSI Capture**: Cell-by-cell terminal
  updates plus `screen%dump_ansi("file.ansi")` for SVG/HTML conversion.

* **Mouse & Resize Support**: SGR extended mouse clicks/scroll wheel
  (`\e[?1006h`) and `SIGWINCH` / Windows console resize handling.

## Quick Start with `fpm`

Add `M_boxes` to your `fpm.toml`:

```toml
[dependencies]
M_boxes = { git = "https://github.com" }
```

### Declarative Form Example

```fortran
program demo
    use M_boxes
    implicit none

    type(screen_t), target :: app
    character(len=56), parameter :: form(8) = [ &
     "# Solver Configuration                           ", &
     "Case Directory: [______________________________] ", &
     "(o) Steady   ( ) Transient   ( ) Harmonic        ", &
     "Turbulence: [k-epsilon | k-omega SST | LES v]    ", &
     "[x] Write VTK Output                             ", &
     "Progress: [========= 50% =========]              ", &
     "Solver Log: [[ 4 rows ]]                         ", &
     "< Run >  < Capture >  < Quit >                   "  &
    ]

    call app%load_form(form, start_row=2, start_col=3)
    call app%bind_button("quit", on_quit)
    call app%run_loop()

contains
    subroutine on_quit()
        call app%quit()
    end subroutine on_quit
end program demo
```

## Declarative Blueprint Syntax

| Syntax | Widget Created | Lookup / Update Helper |
| :--- | :--- | :--- |
| `# Header Text` | Borderless `textbox_t` | — |
| `Title: { Multi-line text }` | Word-wrapped `textbox_t` | — |
| `Label: [________]` | Horizontally scrolling `inputbox_t` | `app%get_value("label")` |
| `[x] Option` / `[ ] Option` | `checkbox_t` | `app%get_checked("option")` |
| `(o) Opt1 ( ) Opt2` | Horizontal `radiogroup_t` | `app%get_selected("opt1")`, `app%get_selected_text("opt1")` |
| `Label: [Opt1 \| Opt2 v]` | Collapsible `dropdown_t` | `app%get_selected("label")`, `app%get_selected_text("label")` |
| `Label: [==== 60% ====]` | `progressbar_t` | `app%set_progress("label", 0.75)` |
| `Title: [[ 6 rows ]]` | Scrollable/searchable `textlog_t` | `app%log_append("title", "msg")` |
| `< Btn 1 >  < Btn 2 >` | Row of `button_t` widgets | `app%bind_button("btn 1", sub)` |

## Standalone Shell Utilities (`tui_*`)

`M_boxes` includes seven command-line utilities so shell scripts can use
the exact same interactive TUI widgets as compiled Fortran programs:

| Command | Purpose | Example |
| :--- | :--- | :--- |
| `tui_calc` | Scientific keypad calculator | `X=$(tui_calc -p "Enter value:" -i 1.0 </dev/tty)` |
| `tui_kb` | Virtual keyboard (`--secret`, `--multiline`) | `MSG=$(tui_kb -p "Commit message:" </dev/tty)` |
| `tui_date` | Calendar & ISO-8601 date/time picker | `D=$(tui_date -p "Start date:" --time </dev/tty)` |
| `tui_file` | File/directory browser (prefix + `*`/`?` glob) | `F=$(tui_file -p "Pick source:" -i "*.f90" </dev/tty)` |
| `tui_log` | `less(1)`-like file/stdin pager with `/` search | `git log -n 40 --oneline \| tui_log --title "Commits"` |
| `tui_choose` | Auto multi-column single/multi-choice menu | `SEL=$(ls *.f90 \| tui_choose --multi -p "Files:")` |
| `tui_confirm` | Yes/No modal dialog with optional text panel | `git status -s \| tui_confirm --stdin "Commit all?"` |

## Built-In Keyboard & Viewport Controls

| Key / Input | Action |
| :--- | :--- |
| `Tab` / `Shift+Tab` | Cycle focus to the next or previous focusable widget |
| `Enter` / `Space` | Activate button, toggle checkbox, or expand/collapse dropdown |
| `Arrow Keys` / `Home` / `End` | Move cursor in `inputbox_t`, change selection in `radiogroup_t`/`dropdown_t`, or scroll `textlog_t` |
| `j`/`k`/`e`/`y`/`Ctrl+E`/`Ctrl+Y` | Scroll focused `textlog_t` down/up 1 line |
| `f`/`b`/`PgDn`/`PgUp`/`Ctrl+F`/`Ctrl+B` | Scroll focused `textlog_t` down/up 1 page (or pan canvas when unfocused) |
| `d`/`u`/`Ctrl+D`/`Ctrl+U` | Scroll focused `textlog_t` down/up half a page |
| `g` / `G` | Jump to top or bottom of focused `textlog_t` |
| `/` / `?` (`n` / `N`) | Incremental forward/backward search in `textlog_t` (`n`/`N` = next/prev match) |
| `Shift+Left` / `Shift+Right` | Scroll the 2D virtual canvas horizontally |
| `Mouse Click / Wheel` | Focus and activate widgets directly, or scroll `textlog_t` and the viewport |
| `Ctrl+L` | Toggle monochrome (`NO_COLOR`) mode |
| `Ctrl+S` | Save a full-canvas ANSI screenshot to `tui_capture_001.ansi` |
| `Esc` / `Ctrl+Q` | Exit `app%run_loop()` and restore standard terminal mode |

## Running Examples and Tests

```bash
fpm test
fpm run --example showcase
fpm run --example fpm_gui
```

### Acknowledgments
* John S. Urban
* *Google Gemini* — Assistance with debugging, and particularly with updating
  the OOP structure and template pattern rendering as adopted from `M_fixedform`.
