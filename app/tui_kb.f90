program tui_kb
   use M_CLI2, only : set_args, sget, lget
   use M_keyboard
   implicit none

   character(len=:), allocatable :: result_str
   logical :: cancelled
   character(len=*),parameter :: help_text(*)=[character(len=80) :: &
    !12345678901234567890123456789012345678901234567890123456789012345678901234567890!
    'NAME                                                                            ', &
    ' tui_kb(1) - [M_boxes] prompt for a string value using a TUI-based              ', &
    '               keyboard widget                                                  ', &
    'SYNOPSIS                                                                        ', &
    '    tui_kb [--prompt "PROMPT"] [--initial "STRING"] [--secret] [--multiline]    ', &
    '                                                                                ', &
    'DESCRIPTION                                                                     ', &
    ' Call the keyboard widget directly and write the result                         ', &
    ' to stdout so the same interface available to M_boxes/M_tui users from          ', &
    ' programs can be used to read strings for use in shell scripts from a           ', &
    ' TUI (Terminal User Interface)                                                  ', &
    'EXAMPLE                                                                         ', &
    ' Usage from a bash(1) shell script:                                             ', &
    '                                                                                ', &
    '    #!/bin/bash                                                                 ', &
    '    A=$(tui_kb -p "Enter A:" -i 0 </dev/tty)                                    ', &
    '    echo A $A                                                                   ', &
    '    exit                                                                        ', &
    '' ]
    !12345678901234567890123456789012345678901234567890123456789012345678901234567890!

   call set_args('&
    & --prompt:p "Enter Text (ENTER/DONE=Submit, ESC=Cancel)" &
    & --initial:i " " &
    & --multiline:m F &
    & --secret:s F', &
    & help_text=help_text)

   call virtual_keyboard_input(         &
      prompt       = sget('prompt'),    &
      initial_text = sget('initial'),   &
      multiline    = lget('multiline'), &
      secret       = lget('secret'),    &
      cancelled    = cancelled,         &
      result_text  = result_str)

   if (cancelled) stop 1
   write(*, '(A)') result_str

end program tui_kb
