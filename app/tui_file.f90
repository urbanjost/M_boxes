
program tui_file
   use M_CLI2, only : set_args, sget, lget, specified
   use M_filepicker
   implicit none
   character(len=:), allocatable :: prompt
   character(len=:), allocatable :: result_path
   logical                       :: cancelled
   character(len=*), parameter   :: help_text(*) = [character(len=80) :: &
      'NAME                                                                            ', &
      '   tui_file(1) - [M_boxes] interactive TUI file and directory browser           ', &
      '                                                                                ', &
      'SYNOPSIS                                                                        ', &
      '   tui_file [--prompt "PROMPT"] [--initial "PATH_OR_PATTERN"] [--dir F]         ', &
      '                                                                                ', &
      'DESCRIPTION                                                                     ', &
      '   Opens an interactive terminal file or directory picker and writes the        ', &
      '   selected path to stdout. Plain filter text matches filenames starting with   ', &
      '   the entered prefix (case-insensitive); use "*" or "?" wildcards for globs    ', &
      '   or substring matches (e.g. "*test*").                                        ', &
      '                                                                                ', &
      'OPTIONS                                                                         ', &
      '   --prompt, -p STR    Header prompt text shown at the top of the screen.       ', &
      '   --initial, -i STR   Initial directory, prefix, or glob pattern (e.g. "*.f90")', &
      '   --dir, -d           Select directories only instead of files.                ', &
      '                                                                                ', &
      'EXAMPLES                                                                        ', &
      '   FILE=$(tui_file -p "Select Fortran File" -i "*.f90" </dev/tty)               ', &
      '   MOD=$(tui_file -p "Select M_ Module" -i "M_" </dev/tty)                      ', &
      '   DIR=$(tui_file -p "Select Output Directory" --dir </dev/tty)                 ', &
      '' ]

   call set_args('--prompt:p " " --initial:i " " --dir:d F', help_text=help_text)
   if (.not. specified('prompt')) then
      if (lget('dir')) then
         prompt = "Select Directory (ENTER=Open, Select=Choose, ESC=Cancel)"
      else
         prompt = "Select File (ENTER=Open/Select, ESC=Cancel)"
      end if
   else
      prompt = sget('prompt')
   end if

   call virtual_file_input( &
      prompt       = prompt, &
      result_path  = result_path, &
      initial_path = sget('initial'), &
      select_dir   = lget('dir'), &
      cancelled    = cancelled)

   if (cancelled) stop 1
   write(*, '(A)') result_path
end program tui_file
