! *unit test* that
! exercises all four exported callback interfaces (|
! button_callback_iface|, |checkbox_callback_iface|, |
! select_callback_iface|, and |resize_callback_iface|) without entering |
! run_loop()| or putting the terminal into raw mode. 
!
! How It Works Headlessly
!
! Because |M_boxes| widgets expose |handle_key| and |handle_mouse| as
! public methods on each widget type, a test suite can simulate synthetic
! keyboard events (|KEY_ENTER|, |KEY_DOWN|, Spacebar |32|) and synthetic
! SGR mouse clicks (|mouse_event_t(button=0, row=..., col=...,
! pressed=.true.)|) directly against the widget instances inside |
! screen_t%widgets(:)%item|. 
!------------------------------------------------------------------------
!> Headless unit test and reference example for all exported M_boxes
!  callback interfaces:
! 
!    - button_callback_iface   (via button_t%init and screen_t%bind_button)
!    - checkbox_callback_iface (via checkbox_t%on_toggle)
!    - select_callback_iface   (via radiogroup_t%on_change and dropdown_t%on_change)
!    - resize_callback_iface   (via screen_t%on_resize)
! 
program test_callbacks
   use M_boxes
   implicit none

   type(screen_t), target :: app
   type(button_t)     :: btn_direct
   type(checkbox_t)   :: chk
   type(radiogroup_t) :: rg
   type(dropdown_t)   :: dd

   character(len=*), parameter :: form(*) = [ character(len=48) :: &
      "# Callback Verification Form", &
      " < Bound Button >" &
   ]

   ! State flags updated by callbacks
   integer :: direct_btn_clicks = 0
   integer :: bound_btn_clicks  = 0
   integer :: chk_toggle_count  = 0
   logical :: last_chk_state    = .false.
   integer :: rg_change_count   = 0
   integer :: last_rg_idx       = 0
   character(len=:), allocatable :: last_rg_text
   integer :: dd_change_count   = 0
   integer :: last_dd_idx       = 0
   character(len=:), allocatable :: last_dd_text
   integer :: resize_count      = 0
   integer :: last_rows         = 0
   integer :: last_cols         = 0

   logical :: handled
   integer :: idx
   type(mouse_event_t) :: click_ev

   ! -------------------------------------------------------------------------
   ! 1. Setup Widgets & Bind All Four Callback Types
   ! -------------------------------------------------------------------------
   call app%load_form(form, start_row=2, start_col=3)
   call app%bind_button("bound button", on_bound_button)

   call btn_direct%init(row=6, col=3, width=18, label="Direct Button", &
      on_click=on_direct_button, id="direct_btn")
   call app%add_widget(btn_direct)

   call chk%init(row=9, col=3, width=24, label="Enable Feature", &
      checked=.false., on_toggle=on_checkbox_toggle, id="feat_chk")
   call app%add_widget(chk)

   call rg%init(row=12, col=3, width=32, title="Mode", &
      options=["Alpha", "Beta ", "Gamma"], selected=1, horizontal=.true., &
      on_change=on_radio_change, id="mode_rg")
   call app%add_widget(rg)

   call dd%init(row=15, col=3, width=28, title="Solver", &
      options=["LU    ", "GMRES ", "Jacobi"], selected=1, &
      on_change=on_dropdown_change, id="solver_dd")
   call app%add_widget(dd)

   app%on_resize => on_screen_resize

   ! -------------------------------------------------------------------------
   ! 2. Test button_callback_iface (Declarative bind_button + Key & Mouse)
   ! -------------------------------------------------------------------------
   idx = app%find_idx("bound button")
   call assert_true(idx > 0, "Declarative button 'bound button' found")

   call app%widgets(idx)%item%handle_key(KEY_ENTER, handled)
   call assert_true(handled .and. bound_btn_clicks == 1, "bind_button triggered via KEY_ENTER")

   click_ev = mouse_event_t(button=0, row=4, col=6, pressed=.true.)
   call app%widgets(idx)%item%handle_mouse(click_ev, handled)
   call assert_true(handled .and. bound_btn_clicks == 2, "bind_button triggered via mouse click")

   ! -------------------------------------------------------------------------
   ! 3. Test button_callback_iface (Direct init on_click)
   ! -------------------------------------------------------------------------
   idx = app%find_idx("direct_btn")
   call assert_true(idx > 0, "Direct button 'direct_btn' found")

   call app%widgets(idx)%item%handle_key(32, handled) ! Spacebar
   call assert_true(handled .and. direct_btn_clicks == 1, "Direct button on_click triggered via Space")

   ! -------------------------------------------------------------------------
   ! 4. Test checkbox_callback_iface
   ! -------------------------------------------------------------------------
   idx = app%find_idx("feat_chk")
   call assert_true(idx > 0, "Checkbox 'feat_chk' found")

   call app%widgets(idx)%item%handle_key(32, handled)
   call assert_true(handled .and. chk_toggle_count == 1 .and. last_chk_state, &
      "Checkbox on_toggle fired with .true.")

   click_ev = mouse_event_t(button=0, row=10, col=5, pressed=.true.)
   call app%widgets(idx)%item%handle_mouse(click_ev, handled)
   call assert_true(handled .and. chk_toggle_count == 2 .and. (.not. last_chk_state), &
      "Checkbox on_toggle fired with .false. on click")

   ! -------------------------------------------------------------------------
   ! 5. Test select_callback_iface on radiogroup_t
   ! -------------------------------------------------------------------------
   idx = app%find_idx("mode_rg")
   call assert_true(idx > 0, "RadioGroup 'mode_rg' found")

   call app%widgets(idx)%item%handle_key(KEY_RIGHT, handled)
   call assert_true(handled .and. rg_change_count == 1 .and. last_rg_idx == 2, &
      "RadioGroup on_change fired on KEY_RIGHT (index 2)")
   call assert_true(last_rg_text == "Beta", "RadioGroup callback received UCS-4 text 'Beta'")

   ! -------------------------------------------------------------------------
   ! 6. Test select_callback_iface on dropdown_t
   ! -------------------------------------------------------------------------
   idx = app%find_idx("solver_dd")
   call assert_true(idx > 0, "Dropdown 'solver_dd' found")

   ! Open dropdown with Enter (should not fire on_change yet), then move down twice
   call app%widgets(idx)%item%handle_key(KEY_ENTER, handled)
   call assert_true(dd_change_count == 0, "Opening dropdown does not fire on_change")

   call app%widgets(idx)%item%handle_key(KEY_DOWN, handled)
   call app%widgets(idx)%item%handle_key(KEY_DOWN, handled)
   call assert_true(dd_change_count == 2 .and. last_dd_idx == 3, &
      "Dropdown on_change fired twice to index 3")
   call assert_true(last_dd_text == "Jacobi", "Dropdown callback received UCS-4 text 'Jacobi'")

   ! -------------------------------------------------------------------------
   ! 7. Test resize_callback_iface
   ! -------------------------------------------------------------------------
   if (associated(app%on_resize)) call app%on_resize(40, 120)
   call assert_true(resize_count == 1 .and. last_rows == 40 .and. last_cols == 120, &
      "Screen on_resize callback received (40, 120)")

   ! Compose virtual buffer to ensure all widgets render cleanly after state updates
   call app%compose()
   call assert_true(app%curr_buf%rows >= 18 .and. app%curr_buf%cols >= 35, &
      "Virtual screen buffer composed cleanly")

   print '(A)', "ALL CALLBACK BINDING TESTS PASSED."

contains

   subroutine on_bound_button()
      bound_btn_clicks = bound_btn_clicks + 1
   end subroutine on_bound_button

   subroutine on_direct_button()
      direct_btn_clicks = direct_btn_clicks + 1
   end subroutine on_direct_button

   subroutine on_checkbox_toggle(checked)
      logical, intent(in) :: checked
      chk_toggle_count = chk_toggle_count + 1
      last_chk_state   = checked
   end subroutine on_checkbox_toggle

   subroutine on_radio_change(selected_idx, selected_text)
      integer, intent(in) :: selected_idx
      character(kind=ucs4, len=*), intent(in) :: selected_text
      rg_change_count = rg_change_count + 1
      last_rg_idx     = selected_idx
      last_rg_text    = ucs4_to_utf8(selected_text)
   end subroutine on_radio_change

   subroutine on_dropdown_change(selected_idx, selected_text)
      integer, intent(in) :: selected_idx
      character(kind=ucs4, len=*), intent(in) :: selected_text
      dd_change_count = dd_change_count + 1
      last_dd_idx     = selected_idx
      last_dd_text    = ucs4_to_utf8(selected_text)
   end subroutine on_dropdown_change

   subroutine on_screen_resize(rows, cols)
      integer, intent(in) :: rows, cols
      resize_count = resize_count + 1
      last_rows    = rows
      last_cols    = cols
   end subroutine on_screen_resize

   subroutine assert_true(cond, msg)
      logical, intent(in) :: cond
      character(len=*), intent(in) :: msg
      if (.not. cond) then
         print '(A, A)', "FAIL: ", msg
         error stop 1
      end if
      print '(A, A)', "PASS: ", msg
   end subroutine assert_true

end program test_callbacks
