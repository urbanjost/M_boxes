! All-in-One Declarative Showcase (example/showcase.f90)
!
! This example declares all 7 widget types in a single ASCII blueprint,
! demonstrates horizontal input scrolling (◀/▶), word-aligned wrapping,
! radio selection, dropdown overlays, live progress updates, and ANSI
! capture—using zero ucs4_ prefixes and zero manual coordinate math:
program showcase
   use M_boxes
   implicit none

   type(screen_t), target :: app

   character(len=58), parameter :: blueprint(11) = [ &
      "# M_boxes: Declarative Fortran 2008 OOP TUI Showcase      ", &
      "Output Path: [____________________________]               ", &
      "(o) Steady-State   ( ) Transient   ( ) Harmonic           ", &
      "Turbulence Model: [k-epsilon | k-omega SST | LES v]       ", &
      "[x] Export VTK Field Data                                 ", &
      "Notes: { Word-aligned wrapping fits long descriptions. }  ", &
      "Solver Progress: [=========== 40% ===========]            ", &
      "Event Log: [[ 4 rows ]]                                   ", &
      "< Step >  < Capture >  < Quit >                           ", &
      "                                                          ", &
      "                                                          "  &
      ]

   call app%load_form(blueprint, start_row=2, start_col=3)

   ! Pre-fill a long path to demonstrate horizontal input scrolling (◂ / ▸)
   select type (ib => app%widgets(app%find_idx("output path"))%item)
    type is (inputbox_t)
      ib%value = utf8_to_ucs4("/scratch/cfd/airfoil_reynolds_1e6/results_final.vtk")
      ib%cursor_pos = len(ib%value)
   end select

   call app%bind_button("step",    on_step)
   call app%bind_button("capture", on_capture)
   call app%bind_button("quit",    on_quit)

   call app%log_append("event log", "Ready! Click dropdown, radio options, or < Step >.")
   call app%run_loop()

contains

   subroutine on_step()
      real, save :: pct = 0.40
      character(len=160) :: msg

      pct = min(1.0, pct + 0.15)
      call app%set_progress("solver progress", pct)

      write(msg, '(A, A, A, A, A, I0, A)') &
         "Regime=", trim(app%get_selected_text("steady-state")), &
         " | Model=", trim(app%get_selected_text("turbulence model")), &
         " | Progress=", nint(pct * 100), "%"
      call app%log_append("event log", trim(msg))
   end subroutine on_step

   subroutine on_capture()
      call app%dump_ansi("showcase_screen.ansi")
      call app%log_append("event log", "Saved full ANSI + UTF-8 frame to showcase_screen.ansi")
   end subroutine on_capture

   subroutine on_quit()
      call app%quit()
   end subroutine on_quit

end program showcase
