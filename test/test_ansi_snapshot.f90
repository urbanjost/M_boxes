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

   ! 1. Build UI, populate inputbox value, and render initial state (default "dark" theme)
   call set_theme("dark")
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
   call assert_contains(ansi_blob, ucs4_to_utf8(char(int(z'256D'), ucs4)), &
      "Unfocused widgets use single-line top-left border (┌)")
   call assert_contains(ansi_blob, ucs4_to_utf8(char(int(z'2611'), ucs4)), &
      "Checked checkbox renders ☑ glyph")
   call assert_contains(ansi_blob, ucs4_to_utf8(char(int(z'25C9'), ucs4)), &
      "Selected radio option renders ◉ glyph")
   call assert_contains(ansi_blob, ucs4_to_utf8(char(int(z'2588'), ucs4)), &
      "Progress bar renders filled block glyph (█)")

   ! Verify rendered text & 256-color default "dark" theme ANSI SGR escape sequences
   call assert_contains(ansi_blob, "Snapshot Test Panel", "Header text rendered")
   call assert_contains(ansi_blob, "Alice", "Initial inputbox value rendered")
   call assert_contains(ansi_blob, char(27) // "[1;27;38;5;220;48;5;237m", &
      "Focused border emits dark-theme bold gold SGR sequence (1;27;38;5;220;48;5;237m)")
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
   call assert_contains(ansi_blob, char(27) // "[1;7;38;5;220;48;5;237m", &
      "Selected dropdown item renders with dark-theme inverse gold SGR (1;7;38;5;220;48;5;237m)")

   ! 3. Verify classic 16-color "terminal" theme SGR sequences
   call set_theme("terminal")
   if (allocated(app%widgets)) deallocate(app%widgets)
   call app%load_form(form, start_row=2, start_col=3)
   call app%dump_ansi(snap_file, rows=24, cols=70)
   ansi_blob = read_file_bytes(snap_file)
   call assert_contains(ansi_blob, char(27) // "[1;27;33;49m", &
      "Terminal theme renders focused border with bold yellow SGR (1;27;33;49m)")

   ! 4. Remove temporary snapshot file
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
      integer :: p, esc_p
      if (index(haystack, needle) == 0) then
         print '(A, A)', "FAIL (missing pattern): ", msg
         p = index(haystack, ucs4_to_utf8(char(int(z'2554'), ucs4)))
         if (p > 0) then
            esc_p = index(haystack(1:p), char(27) // "[", back=.true.)
            if (esc_p > 0) print '(A, A)', "  SGR before ╔: ", haystack(esc_p+1:p-1)
         end if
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
