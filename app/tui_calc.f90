program tui_calc
   use, intrinsic :: iso_fortran_env, only: real64
   use M_CLI2, only : set_args, sget, dget, specified
   use M_numpad
   implicit none

   character(len=:),allocatable :: prompt
   real(real64)                 :: init_val, res_val
   logical                      :: cancelled
   character(len=*),parameter   :: help_text(*)=[character(len=256) :: &
    !12345678901234567890123456789012345678901234567890123456789012345678901234567890!
    'NAME                                                                            ', &
    ' tui_calc(1) - [M_boxes] prompt for a numeric value using a TUI-based           ', &
    '               keypad calculator widget                                         ', &
    'SYNOPSIS                                                                        ', &
    '    tui_calc [--prompt "PROMPT"] [--initial NUMERIC_VALUE]                      ', &
    'DESCRIPTION                                                                     ', &
    ' Call the numeric calculator widget directly and write the result to stdout so  ', &
    ' the same input panels available to programs using M_TUI2(3) can be used to     ', &
    ' read numbers in shell scripts.                                                 ', & 
    '                                                                                ', &
    '                                                          /=>divide             ', &
    '   ╔══════╗ ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌───────┐ i=>inverse            ', &
    '   ║ INV  ║ │ RAD  │ │ CLR  │ │ BKSP │ │ +/-  │ │   ÷   │ d=>degree<==>radian   ', &
    '   ╚══════╝ └──────┘ └──────┘ └──────┘ └──────┘ └───────┘ c=>clear              ', &
    '   ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌───────┐ *,x=>multiply         ', &
    '   │ sin  │ │  ln  │ │  7   │ │  8   │ │  9   │ │   ×   │ s=>sine               ', &
    '   └──────┘ └──────┘ └──────┘ └──────┘ └──────┘ └───────┘ l=>ln                 ', &
    '   ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌───────┐                       ', &
    '   │ cos  │ │log10 │ │  4   │ │  5   │ │  6   │ │   -   │ c=>cosine             ', &
    '   └──────┘ └──────┘ └──────┘ └──────┘ └──────┘ └───────┘                       ', &
    '   ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌───────┐                       ', &
    '   │ tan  │ │ sqrt │ │  1   │ │  2   │ │  3   │ │   +   │ t=>tangent            ', &
    '   └──────┘ └──────┘ └──────┘ └──────┘ └──────┘ └───────┘ r=>radical(sqrt)      ', &
    '   ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌───────┐ \=>reciprocal         ', &
    '   │ abs  │ │ 1/x  │ │  0   │ │  .   │ │gamma │ │ DONE  │ a=>absolute           ', &
    '   └──────┘ └──────┘ └──────┘ └──────┘ └──────┘ └───────┘ q=>quit(done)         ', &
    '   ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌───────┐ [return]=>equal       ', &
    '   │  pi  │ │  e   │ │  EE  │ │floor │ │ ceil │ │   =   │ p=>pi n=>napier       ', &
    '   └──────┘ └──────┘ └──────┘ └──────┘ └──────┘ └───────┘ E=>EE                 ', &
    '                                                                                ', &
    'EXAMPLE                                                                         ', &
    ' Usage from a bash(1) shell script:                                             ', &
    '                                                                                ', &
    '    #!/bin/bash                                                                 ', &
    '    A=$(tui_calc -p "Enter Value:" -i 0.0 </dev/tty)                            ', &
    '    echo A $A                                                                   ', &
    '    exit                                                                        ', &
    !12345678901234567890123456789012345678901234567890123456789012345678901234567890!
    '' ]

   call set_args(' &
    & --prompt:p "Numeric Input (Q/DONE=Accept, ESC=Cancel)" &
    & --initial:i 0',&
    & help_text=help_text)

   prompt=sget('prompt')
   init_val=dget('initial')

   if (specified('initial')) then
      res_val = virtual_number_input(prompt=trim(prompt), initial_val=init_val, cancelled=cancelled)
   else
      res_val = virtual_number_input(prompt=trim(prompt), cancelled=cancelled)
   end if

   if (cancelled) stop 1
   write(*, '(G0.15)') res_val

end program tui_calc
