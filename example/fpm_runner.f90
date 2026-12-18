!> *fpm* build, test, and run launcher (|example/fpm_runner.f90|)* that
!  demonstrates dropping to plain terminal mode so compiler diagnostics,
!  progress output, and interactive program runs stream naturally in full
!  terminal width before returning to the TUI. 
!  Complete Example (|example/fpm_runner.f90|)
!
! Try selecting |run| from the dropdown and typing |--example showcase|
! into *Target / Extra Args*—it will drop to plain terminal mode, launch |
! showcase|, and return cleanly to |fpm_runner| once you exit |showcase|. 
!
program fpm_runner
   use, intrinsic :: iso_fortran_env, only: output_unit, input_unit
   use M_boxes
   implicit none

   type(screen_t), target :: app
   character(len=*), parameter :: form(*) = [ character(len=64) :: &
      "# Fortran Package Manager (fpm) Interactive Runner          ", &
      " Subcommand: [build | test | run | clean v]                 ", &
      "(o) debug   ( ) release   ( ) default                       ", &
      " Target / Extra Args: [____________________________________]", &
      "[x] Verbose output (--verbose)                              ", &
      " Build History: [[ 5 rows ]]                                ", &
      "                                                            ", &
      " < Execute fpm >   < Quit >                                 "  &
   ]

   logical                       :: run_fpm  = .false.
   logical                       :: exit_app = .false.
   character(len=:), allocatable :: subcmd, profile, extra_args, full_cmd
   logical                       :: verbose
   integer                       :: exit_stat

   call app%load_form(form, start_row=2, start_col=3)
   call app%bind_button("execute fpm", on_execute)
   call app%bind_button("quit", on_quit)
   call app%log_append("build history", "Configure fpm options above and click Execute fpm.")

   do
      run_fpm = .false.
      call app%run_loop()

      if (exit_app .or. .not. run_fpm) exit

      ! --- PLAIN TERMINAL MODE ---
      subcmd     = trim(app%get_selected_text("subcommand"))
      profile    = trim(app%get_selected_text("debug"))
      extra_args = trim(app%get_value("target / extra args"))
      verbose    = app%get_checked("verbose output (--verbose)")

      full_cmd = assemble_fpm_cmd(subcmd, profile, extra_args, verbose)

      write(output_unit, '(A)') "------------------------------------------------------------"
      write(output_unit, '(A, A)') "Running: ", full_cmd
      write(output_unit, '(A)') "------------------------------------------------------------"
      flush(output_unit)

      call execute_command_line(full_cmd, wait=.true., exitstat=exit_stat)

      write(output_unit, '(/, A, I0)') "fpm exited with status: ", exit_stat
      write(output_unit, '(A)', advance='no') "Press ENTER to return to TUI..."
      flush(output_unit)
      read(input_unit, '(A)')

      call record_run(full_cmd, exit_stat)
   end do

contains

   subroutine on_execute()
      run_fpm = .true.
      call app%quit()
   end subroutine on_execute

   subroutine on_quit()
      exit_app = .true.
      call app%quit()
   end subroutine on_quit

   function assemble_fpm_cmd(sub, prof, args, is_verbose) result(cmd)
      character(len=*), intent(in)  :: sub, prof, args
      logical, intent(in)           :: is_verbose
      character(len=:), allocatable :: cmd

      cmd = "fpm " // sub

      if (sub /= "clean" .and. prof /= "default") then
         cmd = cmd // " --profile " // prof
      end if

      if (is_verbose) then
         cmd = cmd // " --verbose"
      end if

      if (len_trim(args) > 0) then
         cmd = cmd // " " // trim(args)
      end if
   end function assemble_fpm_cmd

   subroutine record_run(cmd, stat)
      character(len=*), intent(in) :: cmd
      integer, intent(in)          :: stat
      character(len=256)           :: entry

      if (stat == 0) then
         write(entry, '(A, A)') "[OK]   ", trim(cmd)
      else
         write(entry, '(A, I0, A, A)') "[ERR:", stat, "] ", trim(cmd)
      end if
      call app%log_append("build history", trim(entry))
   end subroutine record_run

end program fpm_runner

