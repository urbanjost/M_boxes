program tui_confirm
   use, intrinsic :: iso_fortran_env, only : stdin => input_unit, stdout => output_unit, stderr => error_unit
   use, intrinsic :: iso_c_binding, only : c_int
   use M_CLI2, only : set_args, sget, lget, specified, unnamed
   use M_boxes
   implicit none

   type(screen_t), target        :: app
   type(textbox_t)               :: prompt_lbl
   type(textlog_t)               :: msg_box
   type(button_t)                :: btn_yes, btn_no
   character(len=:), allocatable :: prompt_str, yes_lbl, no_lbl, title_str, msg_str, file_str
   logical                       :: has_panel, default_no, confirmed, read_stdin
   integer                       :: tr, tc, lun, ios, box_w, box_h, start_r, start_c, btn_r, pidx

   character(len=*), parameter :: help_text(*) = [character(len=80) :: &
      'NAME                                                                            ', &
      '   tui_confirm(1) - [M_boxes] interactive Yes/No confirmation TUI dialog        ', &
      '                                                                                ', &
      'SYNOPSIS                                                                        ', &
      '   tui_confirm [PROMPT] [--title "TITLE"] [--message "TEXT"] [--file FILE]      ', &
      '               [--stdin F] [--yes "Yes"] [--no "No"] [--default-no F]           ', &
      '                                                                                ', &
      'DESCRIPTION                                                                     ', &
      '   Displays a centered modal confirmation dialog with [ Yes ] and [ No ]        ', &
      '   buttons and an optional scrollable multi-line text panel (supporting         ', &
      '   vi(1)/less(1)/more(1) scrolling keys and "/" search). Exits with status 0    ', &
      '   when Yes is chosen, or status 1 when No / Esc / Ctrl+Q is chosen.            ', &
      '                                                                                ', &
      'OPTIONS                                                                         ', &
      '   PROMPT               Question text (default: "Are you sure?").               ', &
      '   --title, -t STR      Border title for the multi-line panel (default: "Info").', &
      '   --message, -m STR    Multi-line body text (use \n for explicit line breaks). ', &
      '   --file, -f FILE      Read multi-line body text from FILE.                    ', &
      '   --stdin, -s          Read multi-line body text from stdin.                   ', &
      '   --yes, -y STR        Label for affirmative button (default: "Yes").          ', &
      '   --no, -n STR         Label for negative button (default: "No").              ', &
      '   --default-no, -d     Focus the [ No ] button initially (default: F).         ', &
      '                                                                                ', &
      'CONTROLS                                                                        ', &
      '   Tab / Left / Right / h / l   Switch focus between [ Yes ] and [ No ]         ', &
      '   y / Y                        Immediately confirm Yes (exit 0)                ', &
      '   n / N / q / Esc / Ctrl+Q     Immediately select No (exit 1)                  ', &
      '   j / k / f / b / g / G / /    Scroll and search multi-line panel when focused ', &
      '                                                                                ', &
      'EXAMPLES                                                                        ', &
      '   if tui_confirm "Delete temporary build files?"; then                         ', &
      '      rm -rf build/                                                             ', &
      '   fi                                                                           ', &
      '                                                                                ', &
      '   git status -s | tui_confirm --stdin --title "Pending Changes" "Commit all?"  ', &
      '' ]

   call set_args( &
      ' --title:t "Details" ' // &
      ' --message:m " " '     // &
      ' --file:f " " '        // &
      ' --stdin:s F '         // &
      ' --yes:y "Yes" '       // &
      ' --no:n "No" '         // &
      ' --default-no:d F',       &
      help_text=help_text)

   if (size(unnamed) > 0) then
      prompt_str = join_unnamed()
   else
      prompt_str = 'Are you sure?'
   end if

   title_str  = trim(sget('title'))
   msg_str    = sget('message')
   file_str   = trim(sget('file'))
   read_stdin = lget('stdin')
   yes_lbl    = trim(sget('yes'))
   no_lbl     = trim(sget('no'))
   default_no = lget('default-no')
   confirmed  = .false.

   has_panel = (len_trim(msg_str) > 0) .or. (len_trim(file_str) > 0) .or. read_stdin

   call get_term_size_wrapper(tr, tc)
   app%term_rows = tr
   app%term_cols = tc
   app%on_resize => on_confirm_resize
   app%on_key    => on_confirm_key

   call compute_confirm_layout(tr, tc, box_w, box_h, start_r, start_c, btn_r)

   if (has_panel) then
      call msg_box%init(row=start_r, col=start_c, width=box_w, height=box_h - 4, &
         title=title_str, word_wrap=.true., id='cf_panel')
      call app%add_widget(msg_box)

      if (len_trim(msg_str) > 0)  call append_escaped_lines(trim(msg_str))
      if (len_trim(file_str) > 0) call append_file_lines(file_str)
      if (read_stdin)             call append_stream_lines(stdin)

      ! Start positioned at the top line of the message rather than the tail
      pidx = app%find_idx('cf_panel')
      if (pidx > 0) then
         select type (tl => app%widgets(pidx)%item)
          type is (textlog_t)
            tl%scroll_offset = 0
         end select
      end if

      call prompt_lbl%init(row=start_r + box_h - 4, col=start_c, width=box_w, height=1, &
         title='', text=prompt_str, fg_color=global_theme%focus_fg, borderless=.true., id='cf_prompt')
      call app%add_widget(prompt_lbl)
      app%widgets(size(app%widgets))%item%bg_color = global_theme%canvas_bg
   else
      call prompt_lbl%init(row=start_r, col=start_c, width=box_w, height=1, &
         title='', text=prompt_str, fg_color=global_theme%focus_fg, borderless=.true., id='cf_prompt')
      call app%add_widget(prompt_lbl)
      app%widgets(size(app%widgets))%item%bg_color = global_theme%canvas_bg
   end if

   call btn_yes%init(row=btn_r, col=start_c + max(2, box_w/2 - 15), width=13, label=yes_lbl, &
      on_click=on_yes, fg_color=COLOR_GREEN, id='cf_yes')
   call app%add_widget(btn_yes)

   call btn_no%init(row=btn_r, col=start_c + max(17, box_w/2 + 2), width=13, label=no_lbl, &
      on_click=on_no, fg_color=COLOR_RED, id='cf_no')
   call app%add_widget(btn_no)

   if (default_no) then
      call app%set_focus(app%find_idx('cf_no'))
   else
      call app%set_focus(app%find_idx('cf_yes'))
   end if

   call app%run_loop()

   if (.not. confirmed) stop 1

contains

   subroutine compute_confirm_layout(rows, cols, w, h, sr, sc, br)
      integer, intent(in)  :: rows, cols
      integer, intent(out) :: w, h, sr, sc, br
      if (has_panel) then
         w  = max(36, cols - 4)
         h  = max(8, rows - 2)
         sr = max(1, (rows - h) / 2 + 1)
         sc = max(1, (cols - w) / 2 + 1)
         br = sr + h - 3
      else
         w  = min(max(44, len_trim(prompt_str) + 8), max(30, cols - 4))
         h  = 5
         sr = max(1, (rows - h) / 2 + 1)
         sc = max(1, (cols - w) / 2 + 1)
         br = sr + 2
      end if
   end subroutine compute_confirm_layout

   function join_unnamed() result(res)
      character(len=:), allocatable :: res
      integer                       :: k
      res = ''
      do k = 1, size(unnamed)
         if (len_trim(unnamed(k)) == 0) cycle
         if (len(res) > 0) res = res // ' '
         res = res // trim(unnamed(k))
      end do
   end function join_unnamed

   subroutine get_term_size_wrapper(rows, cols)
      integer, intent(out) :: rows, cols
      integer(c_int)       :: r, c
      call get_term_size(r, c)
      rows = merge(int(r), 24, r > 0)
      cols = merge(int(c), 80, c > 0)
   end subroutine get_term_size_wrapper

   subroutine append_escaped_lines(txt)
      character(len=*), intent(in) :: txt
      integer                      :: p, n, start_p
      n = len(txt)
      start_p = 1
      p = 1
      do while (p <= n)
         if (p < n .and. txt(p:p+1) == '\n') then
            call app%log_append('cf_panel', txt(start_p:p-1))
            p = p + 2
            start_p = p
         else if (ichar(txt(p:p)) == 10) then
            call app%log_append('cf_panel', txt(start_p:p-1))
            p = p + 1
            start_p = p
         else
            p = p + 1
         end if
      end do
      if (start_p <= n) then
         call app%log_append('cf_panel', txt(start_p:n))
      end if
   end subroutine append_escaped_lines

   subroutine append_file_lines(fname)
      character(len=*), intent(in) :: fname
      open(newunit=lun, file=fname, status='old', action='read', iostat=ios)
      if (ios /= 0) then
         write(stderr, '(A)') '<ERROR>*tui_confirm* cannot open file: ' // fname
         stop 2
      end if
      call append_stream_lines(lun)
      close(lun)
   end subroutine append_file_lines

   subroutine append_stream_lines(u)
      integer, intent(in)           :: u
      character(len=:), allocatable :: line
      integer                       :: ier
      do
         ier = read_unbounded_line(u, line)
         if (ier /= 0 .and. len(line) == 0) exit
         call app%log_append('cf_panel', line)
         if (ier /= 0) exit
      end do
   end subroutine append_stream_lines

   function read_unbounded_line(u, line) result(ier)
      integer, intent(in)                        :: u
      character(len=:), allocatable, intent(out) :: line
      integer                                    :: ier, isize
      character(len=1024)                        :: buf
      line = ''
      do
         read(u, pad='yes', iostat=ier, fmt='(A)', advance='no', size=isize) buf
         if (isize > 0) line = line // buf(:isize)
         if (is_iostat_eor(ier)) then
            ier = 0; exit
         else if (is_iostat_end(ier)) then
            if (len(line) > 0) ier = 0
            exit
         else if (ier /= 0) then
            exit
         end if
      end do
   end function read_unbounded_line


   subroutine on_confirm_resize(rows, cols)
      integer, intent(in) :: rows, cols
      integer             :: w, h, sr, sc, br, idx
      call compute_confirm_layout(rows, cols, w, h, sr, sc, br)
      if (has_panel) then
         idx = app%find_idx('cf_panel')
         if (idx > 0) then
            app%widgets(idx)%item%row = sr
            app%widgets(idx)%item%col = sc
            app%widgets(idx)%item%width = w
            app%widgets(idx)%item%height = h - 4
         end if
         idx = app%find_idx('cf_prompt')
         if (idx > 0) then
            app%widgets(idx)%item%row = sr + h - 4
            app%widgets(idx)%item%col = sc
            app%widgets(idx)%item%width = w
         end if
      else
         idx = app%find_idx('cf_prompt')
         if (idx > 0) then
            app%widgets(idx)%item%row = sr
            app%widgets(idx)%item%col = sc
            app%widgets(idx)%item%width = w
         end if
      end if
      idx = app%find_idx('cf_yes')
      if (idx > 0) then
         app%widgets(idx)%item%row = br
         app%widgets(idx)%item%col = sc + max(2, w/2 - 15)
      end if
      idx = app%find_idx('cf_no')
      if (idx > 0) then
         app%widgets(idx)%item%row = br
         app%widgets(idx)%item%col = sc + max(17, w/2 + 2)
      end if
   end subroutine on_confirm_resize


   subroutine on_confirm_key(key_code, handled)
      integer, intent(in)  :: key_code
      logical, intent(out) :: handled
      handled = .false.
      select case (key_code)
       case (ichar('y'), ichar('Y'))
         confirmed = .true.
         call app%quit()
         handled = .true.
       case (ichar('n'), ichar('N'), ichar('q'), ichar('Q'))
         confirmed = .false.
         call app%quit()
         handled = .true.
       case (KEY_LEFT, KEY_RIGHT, ichar('h'), ichar('l'))
         call app%cycle_focus(backward=(key_code == KEY_LEFT .or. key_code == ichar('h')))
         handled = .true.
      end select
   end subroutine on_confirm_key


   subroutine on_yes()
      confirmed = .true.
      call app%quit()
   end subroutine on_yes


   subroutine on_no()
      confirmed = .false.
      call app%quit()
   end subroutine on_no


end program tui_confirm
