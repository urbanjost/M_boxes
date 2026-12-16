program tui_calc
   use, intrinsic :: iso_fortran_env, only: real64
   use M_numpad
   implicit none

   character(len=256) :: arg, prompt, init_str
   real(real64) :: init_val, res_val
   logical :: has_init, cancelled
   integer :: i, argc, ios

   prompt   = "Numeric Input (ENTER/DONE=Accept, ESC=Cancel)"
   has_init = .false.
   init_val = 0.0_real64

   argc = command_argument_count()
   i = 1
   do while (i <= argc)
      call get_command_argument(i, arg)
      select case (trim(arg))
       case ("-p", "--prompt")
         if (i + 1 <= argc) then; i = i + 1; call get_command_argument(i, prompt); end if
       case ("-i", "--initial")
         if (i + 1 <= argc) then
            i = i + 1; call get_command_argument(i, init_str)
            read(init_str, *, iostat=ios) init_val
            if (ios == 0) has_init = .true.
         end if
       case ("-h", "--help")
         write(*, '(A)') "Usage: tui_calc [-p prompt] [-i initial_number]"
         stop 0
      end select
      i = i + 1
   end do

   if (has_init) then
      res_val = virtual_number_input(prompt=trim(prompt), initial_val=init_val, cancelled=cancelled)
   else
      res_val = virtual_number_input(prompt=trim(prompt), cancelled=cancelled)
   end if

   if (cancelled) stop 1
   write(*, '(G0.15)') res_val
end program tui_calc
