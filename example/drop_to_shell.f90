program shell_demo
   use, intrinsic :: iso_fortran_env, only: output_unit, input_unit
   use M_boxes
   implicit none

   type(screen_t), target :: app
   character(len=*), parameter :: form(*) = [ character(len=60) :: &
      "# Shell Command Launcher                            " ,&
      " Command: [________________________________________]" ,&
      " Status Log: [[ 5 rows ]]                           " ,&
      "                                                    " ,&
      " < Run in Shell >   < Quit >                        "  &
   ]

   logical :: want_shell = .false.
   logical :: exit_app   = .false.
   character(len=:), allocatable :: cmd
   integer :: exit_stat, idx

   ! Load declarative layout and bind button callbacks
   call app%load_form(form, start_row=2, start_col=3)
   call app%bind_button("run in shell", on_run_shell)
   call app%bind_button("quit", on_quit)

   ! Pre-populate the Command inputbox with a default command
   idx = app%find_idx("command")
   if (idx > 0) then
      select type (w => app%widgets(idx)%item)
      type is (inputbox_t)
         w%value = utf8_to_ucs4("ls -la")
         w%cursor_pos = len(w%value)
      end select
   end if

   call app%log_append("status log", "Ready. Enter a command and click 'Run in Shell'.")

   ! Outer application loop: alternates between TUI mode and plain terminal mode
   do
      want_shell = .false.
      call app%run_loop()

      if (exit_app .or. .not. want_shell) exit

      ! --- PLAIN TERMINAL MODE ---
      cmd = trim(app%get_value("command"))
      if (len_trim(cmd) == 0) cmd = "echo (No command entered)"

      write(output_unit, '(A)') "========================================"
      write(output_unit, '(A, A)') "Executing: ", cmd
      write(output_unit, '(A)') "========================================"
      flush(output_unit)

      call execute_command_line(cmd, wait=.true., exitstat=exit_stat)

      write(output_unit, '(/, A, I0)') "Command finished with exit status: ", exit_stat
      write(output_unit, '(A)', advance='no') "Press ENTER to return to the TUI..."
      flush(output_unit)
      read(input_unit, '(A)')

      call log_result(cmd, exit_stat)
   end do

contains

   subroutine on_run_shell()
      want_shell = .true.
      call app%quit()
   end subroutine on_run_shell

   subroutine on_quit()
      exit_app = .true.
      call app%quit()
   end subroutine on_quit

   subroutine log_result(executed_cmd, stat)
      character(len=*), intent(in) :: executed_cmd
      integer, intent(in) :: stat
      character(len=256) :: msg

      write(msg, '(A, A, A, I0)') "Ran '", executed_cmd, "' -> exit code ", stat
      call app%log_append("status log", trim(msg))
   end subroutine log_result

end program shell_demo
