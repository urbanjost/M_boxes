!> Interactive File Inspector & Editor Launcher 
!
!  * *Real-World Utility*: Full-screen terminal programs like |vim|, |
!    nano|, |less|, or a Python REPL require full cooked/curses control
!    of the terminal and cannot run inside a widget box. 
!  * *Showcases |M_boxes| Features*: Combines |radiogroup_t| or |
!    dropdown_t| (selecting a file and tool), |checkbox_t| (options like
!    line numbers), |progressbar_t| (visualizing file size or step
!    progress), and |textlog_t| (recording session history). 
!  * *Demonstrates Alternate Screen Buffer*: Keeps your TUI clean while
!    letting |less| or |vi| take over the terminal, then snaps right back
!    to your exact selection state. 
!
program file_launcher
   use, intrinsic :: iso_fortran_env, only: output_unit, input_unit
   use M_boxes
   implicit none

   type(screen_t), target        :: app
   character(len=*), parameter   :: form(*) = [ character(len=64) :: &
      "# Project File Inspector & Launcher"                       ,&
      " Target File: [README.md | fpm.toml | src/M_boxes.f90 v]"  ,&
      "(o) View (less)   ( ) Edit (vi)   ( ) Word Count (wc)"     ,&
      "[x] Show line numbers (for less / wc)"                     ,&
      " Session History: [[ 5 rows ]]"                            ,&
      ""                                                          ,&
      " < Launch Action >   < Custom Shell >   < Quit >"           &
   ]

   integer, parameter            :: ACTION_NONE   = 0
   integer, parameter            :: ACTION_TOOL   = 1
   integer, parameter            :: ACTION_SHELL  = 2

   integer                       :: pending_action = ACTION_NONE
   logical                       :: exit_app       = .false.
   character(len=:), allocatable :: target_file, mode_choice, cmd
   logical                       :: line_nums
   integer                       :: exit_stat

   call app%load_form(form, start_row=2, start_col=3)
   call app%bind_button("launch action", on_launch)
   call app%bind_button("custom shell", on_shell)
   call app%bind_button("quit", on_quit)
   call app%log_append("session history", "Select a file and action, then click Launch.")

   do
      pending_action = ACTION_NONE
      call app%run_loop()

      if (exit_app .or. pending_action == ACTION_NONE) exit

      ! --- PLAIN TERMINAL MODE ---
      if (pending_action == ACTION_TOOL) then
         target_file = trim(app%get_selected_text("target file"))
         mode_choice = trim(app%get_selected_text("view (less)"))
         line_nums   = app%get_checked("show line numbers (for less / wc)")

         cmd = build_command(target_file, mode_choice, line_nums)
         write(output_unit, '(A, A)') "Launching: ", cmd
         flush(output_unit)

         call execute_command_line(cmd, wait=.true., exitstat=exit_stat)

         ! Pause only for non-interactive commands like wc so user can read output
         if (index(mode_choice, "wc") > 0) then
            write(output_unit, '(/, A)', advance='no') "Press ENTER to return to TUI..."
            flush(output_unit)
            read(input_unit, '(A)')
         end if

         call record_history(cmd, exit_stat)

      else if (pending_action == ACTION_SHELL) then
         write(output_unit, '(A)') "Dropped to interactive subshell. Type 'exit' to return to TUI."
         flush(output_unit)
         call execute_command_line("${SHELL:-/bin/sh}", wait=.true., exitstat=exit_stat)
         call record_history("Interactive subshell", exit_stat)
      end if
   end do

contains

   subroutine on_launch()
      pending_action = ACTION_TOOL
      call app%quit()
   end subroutine on_launch

   subroutine on_shell()
      pending_action = ACTION_SHELL
      call app%quit()
   end subroutine on_shell

   subroutine on_quit()
      exit_app = .true.
      call app%quit()
   end subroutine on_quit

   function build_command(fname, mode, use_nums) result(out_cmd)
      character(len=*), intent(in) :: fname, mode
      logical, intent(in) :: use_nums
      character(len=:), allocatable :: out_cmd

      if (index(mode, "less") > 0) then
         if (use_nums) then
            out_cmd = "less -N " // fname
         else
            out_cmd = "less " // fname
         end if
      else if (index(mode, "vi") > 0) then
         out_cmd = "vi " // fname
      else
         if (use_nums) then
            out_cmd = "wc -l -w -c " // fname
         else
            out_cmd = "wc -w -c " // fname
         end if
      end if
   end function build_command

   subroutine record_history(executed, stat)
      character(len=*), intent(in) :: executed
      integer, intent(in) :: stat
      character(len=256) :: line

      write(line, '(A, A, I0, A)') trim(executed), " (status: ", stat, ")"
      call app%log_append("session history", trim(line))
   end subroutine record_history

end program file_launcher
