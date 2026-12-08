! This program showcases *two complementary ways* to switch screens: 
! 
!  1. *Top Tab Bar (|radiogroup_t|)* — Clicking a tab or pressing Left/
!     Right arrows immediately triggers |on_change| to switch screens.
!  2. *Action Buttons (|button_t|)* — Clicking |< Next >| or |< Back >| at
!     the bottom of a form switches screens and transfers live widget
!     values across screens. 
!
!  * *Zero New Library Complexity:* Uses existing |radiogroup_t| (|
!    horizontal=.true.|), |screen_t| arrays, and |load_form(...,
!    start_row=5)| to compose a persistent tab bar above declarative forms. 
!  * *Demonstrates Cross-Screen Data Binding:* Screen 3 automatically
!    pulls values (|get_value|, |get_selected_text|, |get_checked|) from
!    Screens 1 and 2 whenever you switch to it or click |< Refresh
!    Summary >|. 
!  * *Clean Focus Behavior:* Because |nav_tabs| is added first (|
!    widgets(1)|), pressing |Tab| cycles naturally from the top
!    navigation bar down through the active screen's form widgets. 
!
program multi_screen
   use M_boxes
   implicit none

   integer, parameter :: NUM_SCREENS = 3
   integer :: active_screen = 1
   type(screen_t), target :: screens(NUM_SCREENS)
   type(radiogroup_t) :: nav_tabs
   integer :: i

   ! --- Screen 1: Solver Setup ---
   character(len=64), parameter :: form_setup(6) = [ &
      "# 1. Case & Physics Setup                                       ", &
      "Simulation Title: [________________________________________]    ", &
      "Turbulence Model: [Laminar | k-epsilon | k-omega SST | LES v]   ", &
      "[x] Enable Energy Equation                                      ", &
      "                                                                ", &
      "< Next: Numerics >  < Quit >                                    "  &
   ]

   ! --- Screen 2: Numerical Controls ---
   character(len=64), parameter :: form_numerics(6) = [ &
      "# 2. Discretization & Solver Controls                           ", &
      "(o) First-Order Upwind   ( ) Second-Order   ( ) QUICK           ", &
      "Max Iterations:   [__________]                                  ", &
      "[ ] Use Multigrid Preconditioner                                ", &
      "                                                                ", &
      "< Prev: Setup >  < Next: Run & Logs >  < Quit >                 "  &
   ]

   ! --- Screen 3: Execution & Live Summary ---
   character(len=64), parameter :: form_run(5) = [ &
      "# 3. Execution & Summary                                        ", &
      "Completion: [============== 100% ==============]                ", &
      "Summary Log: [[ 5 rows ]]                                       ", &
      "                                                                ", &
      "< Prev: Numerics >  < Refresh Summary >  < Quit >               "  &
   ]

   ! Build all 3 screens with a shared top navigation tab bar at row 1
   do i = 1, NUM_SCREENS
      call nav_tabs%init(row=1, col=3, width=64, title="Navigation (Arrows/Click to Switch)", &
         options=["1. Setup   ", "2. Numerics", "3. Run/Logs"], &
         selected=i, horizontal=.true., on_change=on_tab_selected, fg_color=COLOR_CYAN)
      call screens(i)%add_widget(nav_tabs)
   end do

   ! Load declarative forms below the top tab bar (starting at row 5)
   call screens(1)%load_form(form_setup,    start_row=5, start_col=3)
   call screens(2)%load_form(form_numerics, start_row=5, start_col=3)
   call screens(3)%load_form(form_run,      start_row=5, start_col=3)

   ! Bind navigation & action buttons
   call screens(1)%bind_button("next: numerics", go_screen_2)
   call screens(1)%bind_button("quit",           quit_all)

   call screens(2)%bind_button("prev: setup",      go_screen_1)
   call screens(2)%bind_button("next: run & logs", go_screen_3)
   call screens(2)%bind_button("quit",             quit_all)

   call screens(3)%bind_button("prev: numerics",  go_screen_2)
   call screens(3)%bind_button("refresh summary", update_summary)
   call screens(3)%bind_button("quit",            quit_all)

   ! Main Screen-Switching Loop
   do while (active_screen >= 1 .and. active_screen <= NUM_SCREENS)
      i = active_screen
      active_screen = 0  ! Default to exit if user presses ESC or Ctrl+Q

      ! Keep the top tab selection synchronized before entering the screen
      select type (tab => screens(i)%widgets(1)%item)
      type is (radiogroup_t)
         tab%selected = i
      end select

      if (i == 3) call update_summary()
      call screens(i)%run_loop()
   end do

contains

   subroutine on_tab_selected(selected_idx, selected_text)
      integer, intent(in) :: selected_idx
      character(kind=ucs4, len=*), intent(in) :: selected_text
      integer :: cur
      cur = active_screen
      active_screen = selected_idx
      ! Quit whichever screen is currently running
      call screens(1)%quit()
      call screens(2)%quit()
      call screens(3)%quit()
   end subroutine on_tab_selected

   subroutine go_screen_1()
      active_screen = 1
      call screens(2)%quit()
      call screens(3)%quit()
   end subroutine go_screen_1

   subroutine go_screen_2()
      active_screen = 2
      call screens(1)%quit()
      call screens(3)%quit()
   end subroutine go_screen_2

   subroutine go_screen_3()
      active_screen = 3
      call screens(1)%quit()
      call screens(2)%quit()
   end subroutine go_screen_3

   subroutine quit_all()
      active_screen = 0
      call screens(1)%quit()
      call screens(2)%quit()
      call screens(3)%quit()
   end subroutine quit_all

   subroutine update_summary()
      character(len=:), allocatable :: title_val, turb_val, scheme_val, iter_val
      logical :: has_energy, has_mg

      title_val  = screens(1)%get_value("simulation title")
      if (len_trim(title_val) == 0) title_val = "(Untitled Case)"
      turb_val   = screens(1)%get_selected_text("turbulence model")
      has_energy = screens(1)%get_checked("enable energy equation")

      scheme_val = screens(2)%get_selected_text("first-order upwind")
      iter_val   = screens(2)%get_value("max iterations")
      if (len_trim(iter_val) == 0) iter_val = "1000 (default)"
      has_mg     = screens(2)%get_checked("use multigrid preconditioner")

      call screens(3)%log_append("summary log", "----------------------------------------")
      call screens(3)%log_append("summary log", "Title: " // trim(title_val) // " | Model: " // trim(turb_val))
      call screens(3)%log_append("summary log", "Energy: " // merge("ON ", "OFF", has_energy) // &
         " | Scheme: " // trim(scheme_val))
      call screens(3)%log_append("summary log", "Iters: " // trim(iter_val) // &
         " | Multigrid: " // merge("ON ", "OFF", has_mg))
   end subroutine update_summary

end program multi_screen
