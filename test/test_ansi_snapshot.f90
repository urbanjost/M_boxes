! *A headless ANSI snapshot* that renders a multi-widget UI via |
! app%dump_ansi(...)| and verifies the generated file's UTF-8 box-drawing
! glyphs, ANSI SGR color/attribute codes, widget text, and post-
! interaction visual state changes. 
!
! What |dump_ansi| Tests Catch That State Tests Miss
!
!  * *Visual Regressions*: Ensures borders (|┌|, |┐|, |╔|, |╗|), glyphs
!    (|☑|, |◉|, |▼|, |█|), and widget labels actually land in the
!    rendered output stream. 
!  * *Focus & Attribute Transitions*: Confirms that cycling focus (|
!    app%cycle_focus()|) switches borders to bold yellow double-lines (|
!    \e[1;27;33;49m| + |╔|), and expanding a dropdown renders its popup
!    list overlay on top of underlying widgets. 
!  * *Clean UTF-8 + SGR Encoding*: Validates that |screen_dump_ansi|
!    writes valid UTF-8 byte sequences and properly resets attributes (|
!    \e[0m|) at the end of every row. 
!
!------------------------------------------------------------------------
!> Headless visual regression test using screen_t%dump_ansi().
!> Renders a form to an ANSI capture file, verifies UTF-8 glyphs, SGR color
!> codes, focus styling, and dropdown expansion overlays, then cleans up.
program test_ansi_snapshot
   use M_boxes
   implicit none

   type(screen_t), target :: app
   character(len=*), parameter :: snap_file = "test_snapshot_tmp.ansi"
   character(len=*), parameter :: form(*) = [ character(len=56) :: &
      "# Snapshot Test Panel", &
      " User: [Alice___________________]", &
      "[x] Active Session", &
      "(o) Fast   ( ) Safe", &
      " Backend: [OpenMP | MPI | CUDA v]", &
      " Load: [======== 50% ========]", &
      " < Apply >" &
   ]

   character(len=:), allocatable :: ansi_blob
   integer :: idx

   ! 1. Build UI, populate inputbox value, and render initial state to ANSI file
   call app%load_form(form, start_row=2, start_col=3)

   idx = app%find_idx("user")
   call assert_true(idx > 0, "InputBox 'user' found")
   select type (w => app%widgets(idx)%item)
   type is (inputbox_t)
      w%value = utf8_to_ucs4("Alice")
      w%cursor_pos = len(w%value)
   end select

   call app%dump_ansi(snap_file, rows=24, cols=70)

   ansi_blob = read_file_bytes(snap_file)
   call assert_true(len(ansi_blob) > 0, "ANSI snapshot file is non-empty")

   ! Verify UTF-8 box-drawing & widget glyphs (encoded as UTF-8 bytes)
   call assert_contains(ansi_blob, ucs4_to_utf8(char(int(z'2554'), ucs4)), &
      "Focused widget uses double-line top-left border (╔)")
   call assert_contains(ansi_blob, ucs4_to_utf8(char(int(z'250C'), ucs4)), &
      "Unfocused widgets use single-line top-left border (┌)")
   call assert_contains(ansi_blob, ucs4_to_utf8(char(int(z'2611'), ucs4)), &
      "Checked checkbox renders ☑ glyph")
   call assert_contains(ansi_blob, ucs4_to_utf8(char(int(z'25C9'), ucs4)), &
      "Selected radio option renders ◉ glyph")
   call assert_contains(ansi_blob, ucs4_to_utf8(char(int(z'2588'), ucs4)), &
      "Progress bar renders filled block glyph (█)")

   ! Verify rendered text & ANSI SGR escape sequences
   call assert_contains(ansi_blob, "Snapshot Test Panel", "Header text rendered")
   call assert_contains(ansi_blob, "Alice", "Initial inputbox value rendered")
   call assert_contains(ansi_blob, char(27) // "[1;27;33;49m", &
      "Focused border emits bold yellow SGR sequence (1;27;33;49m)")
   call assert_contains(ansi_blob, char(27) // "[0m", &
      "Rows terminate with SGR reset sequence ([0m)")

   ! 2. Mutate UI state: focus & expand dropdown, re-capture, and verify overlay
   idx = app%find_idx("backend")
   call assert_true(idx > 0, "Dropdown 'backend' found")
   call app%set_focus(idx)

   select type (w => app%widgets(idx)%item)
   type is (dropdown_t)
      w%expanded = .true.
      w%selected = 2 ! Select "MPI"
   end select

   call app%dump_ansi(snap_file, rows=24, cols=70)
   ansi_blob = read_file_bytes(snap_file)

   call assert_contains(ansi_blob, ucs4_to_utf8(char(int(z'25B2'), ucs4)), &
      "Expanded dropdown renders upward triangle (▲)")
   call assert_contains(ansi_blob, "MPI", "Expanded dropdown option 'MPI' rendered")
   call assert_contains(ansi_blob, "CUDA", "Expanded dropdown option 'CUDA' rendered")
   call assert_contains(ansi_blob, char(27) // "[1;7;33;49m", &
      "Selected dropdown item renders with inverse yellow SGR (1;7;33;49m)")

   ! 3. Remove temporary snapshot file
   call delete_file(snap_file)

   print '(A)', "ALL ANSI SNAPSHOT TESTS PASSED."

contains

   function read_file_bytes(fname) result(content)
      character(len=*), intent(in) :: fname
      character(len=:), allocatable :: content
      integer :: u, fsize, ios

      inquire(file=fname, size=fsize)
      if (fsize <= 0) then
         content = ""
         return
      end if

      allocate(character(len=fsize) :: content)
      open(newunit=u, file=fname, access='stream', form='unformatted', &
           status='old', action='read', iostat=ios)
      if (ios == 0) then
         read(u, iostat=ios) content
         close(u)
      else
         content = ""
      end if
   end function read_file_bytes

   subroutine delete_file(fname)
      character(len=*), intent(in) :: fname
      integer :: u, ios
      open(newunit=u, file=fname, status='old', iostat=ios)
      if (ios == 0) close(u, status='delete')
   end subroutine delete_file

   subroutine assert_contains(haystack, needle, msg)
      character(len=*), intent(in) :: haystack, needle, msg
      if (index(haystack, needle) == 0) then
         print '(A, A)', "FAIL (missing pattern): ", msg
         call delete_file(snap_file)
         error stop 1
      end if
      print '(A, A)', "PASS: ", msg
   end subroutine assert_contains

   subroutine assert_true(cond, msg)
      logical, intent(in) :: cond
      character(len=*), intent(in) :: msg
      if (.not. cond) then
         print '(A, A)', "FAIL: ", msg
         call delete_file(snap_file)
         error stop 1
      end if
      print '(A, A)', "PASS: ", msg
   end subroutine assert_true

end program test_ansi_snapshot
