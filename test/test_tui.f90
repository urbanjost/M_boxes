program test_tui
   use M_boxes
   implicit none

   logical :: callback_fired = .false.

   call test_utf8_and_horizontal_scroll()
   call test_word_wrapping()
   call test_all_declarative_widgets()
   call test_ansi_capture()
   call test_viewport_scrolling()
   call test_multicolumn_and_2d_scroll()

   print *, "ALL TUI OOP TESTS PASSED."

contains

   subroutine test_utf8_and_horizontal_scroll()
      type(inputbox_t) :: ib
      logical :: handled
      integer :: k

      call ib%init(row=1, col=1, width=16, title="Math", initial_val="α + β")
      if (len(ib%value) /= 5) error stop "FAIL: UTF-8 initial length mismatch"

      call ib%handle_key(KEY_LEFT, handled)
      call ib%handle_key(KEY_LEFT, handled)
      call ib%handle_key(int(z'0394'), handled)
      if (ib%value /= utf8_to_ucs4("α +Δ β")) error stop "FAIL: UTF-8 mid-string insertion failed"

      ! Type 20 more characters to force horizontal scrolling (vis_w = 12)
      do k = 1, 20
         call ib%handle_key(ichar('x'), handled)
      end do
      if (ib%scroll_offset <= 0) error stop "FAIL: InputBox did not scroll horizontally"
   end subroutine test_utf8_and_horizontal_scroll

   subroutine test_word_wrapping()
      type(ucs4_item_t), allocatable :: wrapped(:)
      call wrap_ucs4_lines(utf8_to_ucs4("Fortran object oriented terminal widgets"), 15, wrapped)
      if (size(wrapped) /= 4) error stop "FAIL: Word-aligned wrapping line count mismatch"
      if (wrapped(1)%text /= utf8_to_ucs4("Fortran object")) error stop "FAIL: Line 1 wrap break wrong"
      if (wrapped(2)%text /= utf8_to_ucs4("oriented")) error stop "FAIL: Line 2 wrap break wrong"
      if (wrapped(3)%text /= utf8_to_ucs4("terminal")) error stop "FAIL: Line 3 wrap break wrong"
      if (wrapped(4)%text /= utf8_to_ucs4("widgets")) error stop "FAIL: Line 4 wrap break wrong"
   end subroutine test_word_wrapping

   subroutine test_all_declarative_widgets()
      type(screen_t) :: scr
      type(mouse_event_t) :: mev
      logical :: handled
      character(len=55), parameter :: tmpl(8) = [ &
         "# Control Form                                         ", &
         "Solver: [____________]                                 ", &
         "(o) Steady   ( ) Transient                             ", &
         "Scheme: [Upwind | Central | QUICK v]                   ", &
         "[x] Enable Logging                                     ", &
         "Progress: [====== 50% ======]                          ", &
         "Log: [[ 3 rows ]]                                      ", &
         "< Apply >                                              "  &
         ]

      call scr%load_form(tmpl, start_row=1, start_col=1)
      if (size(scr%widgets) /= 8) error stop "FAIL: Declarative form widget count mismatch"
      if (scr%get_selected_text("steady") /= "Steady") error stop "FAIL: Radio default selection failed"
      if (scr%get_selected_text("scheme") /= "Upwind") error stop "FAIL: Dropdown default selection failed"
      if (.not. scr%get_checked("enable logging")) error stop "FAIL: Checkbox initial state failed"

      call scr%log_append("log", "First wrapped log message")
      call scr%bind_button("apply", dummy_click)
      mev = mouse_event_t(button=0, row=24, col=4, pressed=.true.)
      call scr%widgets(8)%item%handle_mouse(mev, handled)
      if (.not. callback_fired) error stop "FAIL: Declarative button mouse callback failed"
   end subroutine test_all_declarative_widgets

   subroutine test_ansi_capture()
      type(screen_t) :: scr
      type(textbox_t) :: tb
      integer :: u, ios
      character(len=256) :: first_line
      logical :: file_exists

      call tb%init(row=1, col=1, width=24, height=3, title="Capture", text="SVG Ready")
      call scr%add_widget(tb)
      call scr%dump_ansi("test_capture.ansi", rows=6, cols=30)

      inquire(file="test_capture.ansi", exist=file_exists)
      if (.not. file_exists) error stop "FAIL: dump_ansi did not create output file"

      open(newunit=u, file="test_capture.ansi", status="old", action="read", iostat=ios)
      if (ios /= 0) error stop "FAIL: could not open dump_ansi output"
      read(u, '(A)', iostat=ios) first_line
      close(u, status="delete")

      if (index(first_line, achar(27) // "[") == 0) error stop "FAIL: missing ANSI escapes"
   end subroutine test_ansi_capture

   subroutine dummy_click()
      callback_fired = .true.
   end subroutine dummy_click

    subroutine test_viewport_scrolling()
        type(screen_t) :: scr
        type(inputbox_t) :: top_ib, bottom_ib

        scr%term_rows = 10
        scr%term_cols = 40

        call top_ib%init(row=2, col=2, width=25, title="Top Field", id="top")
        call bottom_ib%init(row=22, col=2, width=25, title="Bottom Field", id="bottom")

        call scr%add_widget(top_ib)
        call scr%add_widget(bottom_ib)
        if (scr%view_row /= 0) error stop "FAIL: Initial view_row should be 0"

        ! Focusing widget 2 at row 22 inside a 10-row terminal must scroll view_row >= 15
        call scr%set_focus(2)
        if (scr%view_row < 15) error stop "FAIL: Viewport did not auto-scroll to focused widget"
    end subroutine test_viewport_scrolling

   subroutine test_multicolumn_and_2d_scroll()
      type(screen_t) :: scr
      integer :: idx_left, idx_right, idx_bottom
      character(len=44), parameter :: multi_tmpl(7) = [ &
         "# Column 1                                  ", &
         "Left Field: [____________________]          ", &
         "||                                          ", &
         "# Column 2                                  ", &
         "Right Field: [____________________]         ", &
         "Extra Row 1: [____________________]         ", &
         "Bottom Right: [____________________]        "  &
      ]

      scr%term_rows = 8
      scr%term_cols = 35

      call scr%load_form(multi_tmpl, start_row=2, start_col=2)
      call scr%compose()

      idx_left   = scr%find_idx("left field")
      idx_right  = scr%find_idx("right field")
      idx_bottom = scr%find_idx("bottom right")

      if (idx_left == 0 .or. idx_right == 0 .or. idx_bottom == 0) then
         error stop "FAIL: Multi-column widget lookup failed"
      end if

      ! Verify "||" placed Column 2 to the right of Column 1
      if (scr%widgets(idx_right)%item%col <= scr%widgets(idx_left)%item%col + scr%widgets(idx_left)%item%width) then
         error stop "FAIL: Multi-column break '||' did not advance column coordinate"
      end if

      ! Focusing Bottom Right must auto-scroll both vertically (view_row > 0) and horizontally (view_col > 0)
      call scr%set_focus(idx_bottom)
      if (scr%view_row <= 0) error stop "FAIL: 2D focus auto-scroll failed vertically (view_row)"
      if (scr%view_col <= 0) error stop "FAIL: 2D focus auto-scroll failed horizontally (view_col)"

      ! Manual scroll_view back to origin
      call scr%scroll_view(-100, -100)
      if (scr%view_row /= 0 .or. scr%view_col /= 0) then
         error stop "FAIL: scroll_view did not clamp back to (0, 0)"
      end if
   end subroutine test_multicolumn_and_2d_scroll

end program test_tui
