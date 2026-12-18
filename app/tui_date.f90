program tui_date
   use M_CLI2, only : set_args, sget, lget
   use M_datepicker
   implicit none

   character(len=:), allocatable :: result_date
   logical                       :: cancelled
   character(len=*),parameter    :: help_text(*)=[character(len=256) :: &
    !12345678901234567890123456789012345678901234567890123456789012345678901234567890!
    'NAME                                                                            ', &
    ' tui_date(1) - [M_boxes] prompt for a date value using a TUI-based widget       ', &
    'SYNOPSIS                                                                        ', &
    '    tui_date [--prompt "PROMPT"] [--initial "YYYY-MM-DD[THH:MM:SS]"] [--time F] ', &
    'DESCRIPTION                                                                     ', &
    ' Call the date pad widget directly and write the result to stdout so the same   ', &
    ' widget available to M_boxes/M_tui users from programs can be used to read      ', &
    ' dates for use in shell scripts.                                                ', &
    '                                                                                ', &
    '   Select Date (Arrows/Click=Pick, ENTER/Done=Accept, ESC=▸                     ', &
    '   ┌─ Selected ───────────────────────────────────────────┐                     ', &
    '   │ 2026-12-17T22:55:10                                  │                     ', &
    '   └──────────────────────────────────────────────────────┘                     ', &
    '   ┌───────┐ ┌───────┐ ┌────────────┐ ┌───────┐ ┌─────────┐                     ', &
    '   │[ <<Yr │ │[ <Mo ]│ │ [ Today ]  │ │[ Mo> ]│ │[ Yr>> ] │                     ', &
    '   └───────┘ └───────┘ └────────────┘ └───────┘ └─────────┘                     ', &
    '   ╔═ December 2026 ══════════════════════════════════════╗                     ', &
    '   ║     Su     Mo     Tu     We     Th     Fr     Sa     ║                     ', &
    '   ║                    1      2      3      4      5     ║                     ', &
    '   ║      6      7      8      9     10     11     12     ║                     ', &
    '   ║     13     14     15     16     17     18     19     ║                     ', &
    '   ║     20     21     22     23     24     25     26     ║                     ', &
    '   ║     27     28     29     30     31                   ║                     ', &
    '   ║                                                      ║                     ', &
    '   ╚══════════════════════════════════════════════════════╝                     ', &
    '   ┌──────┐ ┌──────┐  ┌──────┐ ┌──────┐  ┌──────┐ ┌───────┐                     ', &
    '   │[ H- ]│ │[ H+ ]│  │[ M- ]│ │[ M+ ]│  │[ S- ]│ │[ S+ ] │                     ', &
    '   └──────┘ └──────┘  └──────┘ └──────┘  └──────┘ └───────┘                     ', &
    '   ┌─────────────────────────┐  ┌─────────────────────────┐                     ', &
    '   │        [ Done ]         │  │       [ Cancel ]        │                     ', &
    '   └─────────────────────────┘  └─────────────────────────┘                     ', &
    'EXAMPLE                                                                         ', &
    ' Usage from a bash(1) shell script:                                             ', &
    '                                                                                ', &
    '    #!/bin/bash                                                                 ', &
    '    DATE=$(tui_date -p "Enter YYYY-MM-DD :" -i 0 </dev/tty)                     ', &
    '    echo DATE $DATE                                                             ', &
    '    TIME=$(tui_date -p "Enter YYYY-MM-DDTHH:MM:SS :" --time -i 0 </dev/tty)     ', &
    '    echo TIME $TIME                                                             ', &
    '    exit                                                                        ', &
    '' ]
    !12345678901234567890123456789012345678901234567890123456789012345678901234567890!

   call set_args( '&
   & --prompt:p "Select Date (Arrows/Click=Pick, ENTER/Done=Accept, ESC=Cancel)" &
   & --initial:i " " &
   & --time:t F',    &
   help_text=help_text)

   call virtual_date_input(           &
      prompt       = sget('prompt'),  &
      result_date  = result_date,     &
      initial_date = sget('initial'), &
      with_time    = lget('time'),    &
      cancelled    = cancelled)

   if (cancelled) stop 1
   write(*, '(A)') result_date
end program tui_date
