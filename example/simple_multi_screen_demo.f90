!
!> Key Mechanics in |M_boxes|
!
!  * *State Persistence:* Because |scr_config| and |scr_monitor| remain
!    allocated in memory for the lifetime of the program, typing text or
!    toggling checkboxes on Screen 1 stays intact when you switch to
!    Screen 2 and back. 
!  * *Clean Exit on |ESC| / |Ctrl+Q|:* |screen_run_loop()| natively exits
!    on |KEY_ESC| or |Ctrl+Q| without calling a button callback. Setting
!    |active_screen = 0| right before calling |run_loop()| ensures
!    pressing |ESC| cleanly exits the entire application instead of
!    reopening the same screen. 
!  * *Button ID Normalization:* |load_form| automatically converts widget
!    labels to lowercase for their lookup |id| (e.g., |< Go to Monitor >|
!    becomes |"go to monitor"|). 
!
program multi_screen_demo
   use M_boxes
   implicit none

   ! State tracker: 1 = Config Screen, 2 = Monitor Screen, 0 = Exit
   integer :: active_screen = 1
   type(screen_t), target :: scr_config, scr_monitor

   ! Declarative blueprint for Screen 1
   character(len=60), parameter :: config_form(7) = [ &
      "# [ Screen 1 of 2: Solver Configuration ]                   ", &
      "Case Name:   [__________________________________]           ", &
      "Method:      [Euler | Runge-Kutta 4 | Crank-Nicolson v]     ", &
      "[x] Enable Adaptive Time-Stepping                           ", &
      "                                                            ", &
      "< Go to Monitor >  < Quit >                                 ", &
      "                                                            "  &
   ]

   ! Declarative blueprint for Screen 2
   character(len=60), parameter :: monitor_form(6) = [ &
      "# [ Screen 2 of 2: Execution Monitor ]                      ", &
      "Status:      [============ 75% ============]                ", &
      "Event Log:   [[ 5 rows ]]                                   ", &
      "                                                            ", &
      "< Go to Config >  < Log Status >  < Quit >                  ", &
      "                                                            "  &
   ]

   ! 1. Initialize Screen 1 (Configuration)
   call scr_config%load_form(config_form, start_row=2, start_col=3)
   call scr_config%bind_button("go to monitor", switch_to_monitor)
   call scr_config%bind_button("quit", exit_program)

   ! 2. Initialize Screen 2 (Monitor)
   call scr_monitor%load_form(monitor_form, start_row=2, start_col=3)
   call scr_monitor%bind_button("go to config", switch_to_config)
   call scr_monitor%bind_button("log status", append_config_to_log)
   call scr_monitor%bind_button("quit", exit_program)

   call scr_monitor%log_append("event log", "System ready. Click 'Log Status' to read Screen 1.")

   ! 3. Main Screen-Switching Loop
   do while (active_screen /= 0)
      select case (active_screen)
      case (1)
         ! Reset active_screen to 0 in case user exits via ESC or Ctrl+Q
         active_screen = 0
         call scr_config%run_loop()
      case (2)
         active_screen = 0
         call scr_monitor%run_loop()
      end select
   end do

contains

   subroutine switch_to_monitor()
      active_screen = 2
      call scr_config%quit()
   end subroutine switch_to_monitor

   subroutine switch_to_config()
      active_screen = 1
      call scr_monitor%quit()
   end subroutine switch_to_config

   subroutine exit_program()
      active_screen = 0
      call scr_config%quit()
      call scr_monitor%quit()
   end subroutine exit_program

   ! Demonstrates reading state from Screen 1 while interacting with Screen 2
   subroutine append_config_to_log()
      character(len=:), allocatable :: case_name, method
      logical :: adaptive

      case_name = scr_config%get_value("case name")
      if (len_trim(case_name) == 0) case_name = "<unnamed>"
      method    = scr_config%get_selected_text("method")
      adaptive  = scr_config%get_checked("enable adaptive time-stepping")

      call scr_monitor%log_append("event log", &
         "Case: " // trim(case_name) // " | Method: " // trim(method) // &
         " | Adaptive: " // merge("ON ", "OFF", adaptive))
   end subroutine append_config_to_log

end program multi_screen_demo
