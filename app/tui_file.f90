program tui_file
   use M_CLI2, only : set_args, sget, lget, specified
   use M_filepicker
   implicit none
   character(len=:),allocatable  :: prompt
   character(len=:),allocatable  :: result_path
   logical                       :: cancelled
   character(len=*),parameter    :: help_text(*)=[character(len=80) :: &
    !12345678901234567890123456789012345678901234567890123456789012345678901234567890!
    'NAME                                                                            ', &
    ' tui_file(1) - [M_boxes] prompt for a numeric value using a TUI-based           ', &
    '               numeric keypad calculator widget                                 ', &
    'SYNOPSIS                                                                        ', &
    '    tui_file [--prompt " "] [--initial " "] [--dir F]                           ', &
    'DESCRIPTION                                                                     ', &
    ' Call the file-finder widget directly and write the result                      ', &
    ' to stdout so the same interface available to M_boxes/M_tui users from          ', &
    ' programs can be used to read filenames for use in shell scripts from a         ', &
    ' TUI (Terminal User Interface)                                                  ', &
    'EXAMPLE                                                                         ', &
    ' Usage from a bash(1) shell script:                                             ', &
    '                                                                                ', &
    '    #!/bin/bash                                                                 ', &
    '    FILE=$(tui_file -p "Select File" -i "" </dev/tty)                           ', &
    '    echo FILE $FILE                                                             ', &
    '    DIR=$(tui_file -p "Select Directory" -i "" --dir </dev/tty)                 ', &
    '    echo DIR $DIR                                                               ', &
    '    exit                                                                        ', &
    '' ]
    !12345678901234567890123456789012345678901234567890123456789012345678901234567890!

   call set_args('--prompt:p " " --initial:i " " --dir:d F',help_text=help_text)
   if(.not.specified('prompt'))then
      if(lget('dir'))then
         prompt = "Select Directory (ENTER=Open, Select=Choose, ESC=Cancel)"
      else
         prompt = "Select File (ENTER=Open/Select, ESC=Cancel)"
      endif
   else
      prompt=sget('prompt')
   endif

   call virtual_file_input( &
      prompt       = prompt, &
      result_path  = result_path, &
      initial_path = sget('initial'), &
      select_dir   = lget('dir'), &
      cancelled    = cancelled)

   if (cancelled) stop 1
   write(*, '(A)') result_path
end program tui_file
