# M_boxes

![fpm_gui snapshot](docs/images/fpm_screen.png)

A zero-dependency, pure Fortran 2008 (`ISO_10646` UCS-4) Object-Oriented
Text User Interface (TUI) widget framework with cross-platform POSIX
and Windows 10/11 Virtual Terminal support.

## Features

* **7 Polymorphic Widgets**: `textbox_t`, `inputbox_t`, `button_t`,
`checkbox_t`, `radiogroup_t`, `dropdown_t`, and `textlog_t`, plus
`progressbar_t`.

* **Declarative ASCII/UTF-8 Form Blueprints**: Build complete interactive
interfaces from plain text layouts via `screen%load_form(...)`.

* **Full UTF-8 Support**: Internal `ISO_10646` (`kind=4`) representation
with standard-conforming `utf8_to_ucs4` and `ucs4_to_utf8` converters—no
compiler-specific charset flags required.

* **Viewport & Input Scrolling**: Automatic focus-following viewport
panning (`PageUp`/`PageDown`/wheel) for forms larger than the terminal,
plus horizontal panning (`◂`/`▸`) in input boxes and word-aligned
wrapping in text boxes and logs.

* **Flicker-Free Diff Rendering & ANSI Capture**: Cell-by-cell terminal
updates plus `screen%dump_ansi("file.ansi")` for SVG/HTML conversion
(`ansi2html`).

* **Mouse & Resize Support**: SGR extended mouse clicks/scroll wheel
(`\e[?1006h`) and `SIGWINCH` / Windows console resize handling.

## Quick Start with `fpm`

Add `M_boxes` to your `fpm.toml`:

```toml
[dependencies]
M_boxes = { git = "https://github.com/urbanjost/M_boxes" }
```

### Declarative Form Example

```fortran
program demo
    use M_boxes
    implicit none

    type(screen_t), target :: app
    character(len=56), parameter :: form(8) = [ &
        "# Solver Configuration                                  ", &
        "Case Directory: [______________________________]        ", &
        "(o) Steady   ( ) Transient   ( ) Harmonic               ", &
        "Turbulence: [k-epsilon | k-omega SST | LES v]           ", &
        "[x] Write VTK Output                                    ", &
        "Progress: [========= 50% =========]                     ", &
        "Solver Log: [[ 4 rows ]]                                ", &
        "< Run >  < Capture >  < Quit >                          "  &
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
| `Title: [[ 6 rows ]]` | Word-wrapped `textlog_t` | `app%log_append("title", "msg")` |
| `< Btn 1 >  < Btn 2 >` | Row of `button_t` widgets | `app%bind_button("btn 1", sub)` |
|## Event Callbacks & Interfaces

`M_boxes` exports four `abstract interface` definitions so user code can write strongly-typed event handlers and custom widget helper wrappers:

| Interface | Used By | Signature |
| :--- | :--- | :--- |
| `button_callback_iface` | `button_t%on_click`, `app%bind_button(...)` | `subroutine ()` |
| `checkbox_callback_iface` | `checkbox_t%on_toggle` | `subroutine (checked)` (`logical, intent(in)`) |
| `select_callback_iface` | `radiogroup_t%on_change`, `dropdown_t%on_change` | `subroutine (selected_idx, selected_text)` (`integer`, `character(kind=ucs4, len=*)`) |
| `resize_callback_iface` | `screen_t%on_resize` | `subroutine (rows, cols)` (`integer, intent(in)`) |

## Built-In Keyboard & Viewport Controls

| Key / Input | Action |
| :--- | :--- |
| `Tab` | Cycle focus to the next focusable widget |
| `Enter` / `Space` | Activate button, toggle checkbox, or expand/collapse dropdown |
| `Arrow Keys` | Move cursor in `inputbox_t`, change selection in `radiogroup_t`/`dropdown_t`, or scroll `textlog_t` |
| `PageUp` / `PageDown` | Scroll the 2D virtual canvas vertically when widgets extend past terminal height |
| `Shift+Left` / `Shift+Right` | Scroll the 2D virtual canvas horizontally |
| `Mouse Click / Wheel` | Focus and activate widgets directly, or scroll `textlog_t` and the viewport |
| `Ctrl+S` | Save a full-canvas ANSI screenshot to `tui_capture.ansi` |
| `Esc` / `Ctrl+Q` | Exit `app%run_loop()` and restore standard terminal mode |

## Switching Between TUI Mode and Plain Terminal Mode

`app%run_loop()` cleanly restores terminal cooked mode, disables mouse tracking, and shows the cursor whenever `app%quit()` is called. To run interactive shell commands or standard Fortran `read`/`write` I/O mid-session and return to the TUI:

```fortran
do
   run_shell = .false.
   call app%run_loop()          ! Enters raw TUI mode
   if (.not. run_shell) exit    ! User pressed Esc, Ctrl+Q, or Quit

   ! Now in standard cooked terminal mode:
   call execute_command_line("ls -la", wait=.true.)
end do
```

## Running Examples and Tests

```bash
fpm test
fpm run --example showcase
fpm run --example fpm_gui
```
### *Acknowledgments
          o John S. Urban
          o *Google Gemini* — Assistance with debugging, and particularly with updating
            the OOP structure and template pattern rendering as adopted from M_fixedform.
