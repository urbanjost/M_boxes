program tui_kb
   use M_keyboard
   implicit none

   character(len=256) :: arg, prompt, init_txt
   character(len=:), allocatable :: result_str
   logical :: multiline, secret, cancelled
   integer :: i, argc

   prompt    = "Enter Text (ENTER/DONE=Submit, ESC=Cancel)"
   init_txt  = ""
   multiline = .false.
   secret    = .false.

   argc = command_argument_count()
   i = 1
   do while (i <= argc)
      call get_command_argument(i, arg)
      select case (trim(arg))
       case ("-p", "--prompt")
         if (i + 1 <= argc) then; i = i + 1; call get_command_argument(i, prompt); end if
       case ("-i", "--initial")
         if (i + 1 <= argc) then; i = i + 1; call get_command_argument(i, init_txt); end if
       case ("-m", "--multiline")
         multiline = .true.
       case ("-s", "--secret")
         secret = .true.
       case ("-h", "--help")
         write(*, '(A)') "Usage: tui_kb [-p prompt] [-i initial] [-m] [-s]"
         stop 0
      end select
      i = i + 1
   end do

   call virtual_keyboard_input( &
      prompt       = trim(prompt), &
      result_text  = result_str, &
      initial_text = trim(init_txt), &
      multiline    = multiline, &
      secret       = secret, &
      cancelled    = cancelled)

   if (cancelled) stop 1
   write(*, '(A)') result_str
end program tui_kb
