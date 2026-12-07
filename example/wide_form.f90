!> a 3-column wide and tall declarative
! form example designed specifically to exercise *2D viewport scrolling*
! (both vertical |PageUp|/|PageDown| and horizontal |Shift+Left|/|
! Shift+Right|, plus |Tab| focus-following across columns and rows). 
program wide_form
   use tui_oop
   implicit none

   type(screen_t), target :: app

   character(len=58), parameter :: blueprint(23) = [ &
      "# Column 1: Mesh & Geometry Setup                         ", &
      "Case Directory: [_________________________________]       ", &
      "Grid File:      [_________________________________]       ", &
      "(o) Structured   ( ) Unstructured   ( ) Hybrid            ", &
      "Mesh Quality:   [============= 85% =============]         ", &
      "[x] Enable Adaptive Mesh Refinement (AMR)                 ", &
      "Notes: { Tab auto-scrolls 2D viewport across columns. }   ", &
      "||                                                        ", &
      "# Column 2: Physics & Turbulence Models                   ", &
      "Flow Regime:    [Subsonic | Transonic | Supersonic v]     ", &
      "Turbulence:     [Laminar | k-epsilon | k-omega SST v]     ", &
      "Wall Treatment: (o) Wall Functions   ( ) Low-Re           ", &
      "Mach Number:    [______________________]                  ", &
      "Reynolds Num:   [______________________]                  ", &
      "[ ] Enable Energy Equation (Compressible)                 ", &
      "||                                                        ", &
      "# Column 3: Solver Execution & Live Monitor               ", &
      "Linear Solver:  [GMRES | BiCGSTAB | CG | Direct LU v]     ", &
      "Max Iterations: [__________________]                      ", &
      "Convergence:    [======== 35% ========]                   ", &
      "Solver Log:     [[ 6 rows ]]                              ", &
      "< Step >  < Capture >  < Quit >                           ", &
      "                                                          "  &
   ]

   call app%load_form(blueprint, start_row=2, start_col=3)

   ! Pre-populate input fields
   call set_input("case directory", "/scratch/cfd/cases/delta_wing_mach_2p4/run01")
   call set_input("grid file",      "delta_wing_12M_cells.cgns")
   call set_input("mach number",    "2.40")
   call set_input("reynolds num",   "6.5e6")
   call set_input("max iterations", "2500")

   call app%bind_button("step",    on_step)
   call app%bind_button("capture", on_capture)
   call app%bind_button("quit",    on_quit)

   call app%log_append("solver log", "3-column layout loaded (~160 cols wide).")
   call app%log_append("solver log", "Use TAB, Shift+Left/Right, or PgUp/PgDn to pan.")

   call app%run_loop()

contains

   subroutine set_input(id, text)
      character(len=*), intent(in) :: id, text
      integer :: idx
      idx = app%find_idx(id)
      if (idx > 0) then
         select type (ib => app%widgets(idx)%item)
         type is (inputbox_t)
            ib%value = utf8_to_ucs4(text)
            ib%cursor_pos = len(ib%value)
            ib%scroll_offset = max(0, ib%cursor_pos - max(1, ib%width - 5))
         end select
      end if
   end subroutine set_input

   subroutine on_step()
      real, save :: pct = 0.35
      character(len=180) :: msg

      pct = min(1.0, pct + 0.15)
      call app%set_progress("convergence", pct)

      write(msg, '(A, A, A, A, A, A, A, I0, A)') &
         "Regime=", trim(app%get_selected_text("flow regime")), &
         " | Turb=", trim(app%get_selected_text("turbulence")), &
         " | Solver=", trim(app%get_selected_text("linear solver")), &
         " | ", nint(pct * 100), "%"
      call app%log_append("solver log", trim(msg))
   end subroutine on_step

   subroutine on_capture()
      call app%dump_ansi("wide_form_full.ansi")
      call app%log_append("solver log", "Captured full 3-column canvas to wide_form_full.ansi")
   end subroutine on_capture

   subroutine on_quit()
      call app%quit()
   end subroutine on_quit

end program wide_form
!
!  * *|Tab|*: Cycles through controls across Columns 1, 2, and 3,
!    automatically panning |view_row| and |view_col| to keep the active
!    widget framed inside your terminal. 
!  * *|Shift+Left| / |Shift+Right|* (or |Shift+MouseWheel|): Pans the
!    viewport horizontally across the 3 columns with the yellow bottom
!    scrollbar thumb (|━|) tracking your horizontal position. 
!  * *|PageUp| / |PageDown|* (or |MouseWheel|): Pans vertically with the
!    yellow right-edge scrollbar thumb (|┃|) tracking your vertical
!    position. 
!  * *|< Capture >| or |Ctrl+S|*: Exports the entire ~160-column virtual
!    canvas (unclipped by your physical terminal size) to |
!    wide_form_full.ansi| / |tui_capture.ansi|. 
