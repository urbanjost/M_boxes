program tui_log
   use, intrinsic :: iso_fortran_env, only : stdin => input_unit, stdout => output_unit, stderr => error_unit
   use, intrinsic :: iso_c_binding, only : c_int
   use M_CLI2, only : set_args, sget, lget, iget, specified, unnamed
   use M_boxes
   implicit none

   type(screen_t), target        :: app
   type(textlog_t)               :: viewer
   type(textbox_t)               :: status_bar
   character(len=:), allocatable :: title_str, search_str, fname
   integer                       :: start_line, tr, tc, i, lun, ios
   logical                       :: wrap_lines, follow_end

   character(len=*), parameter :: help_text(*) = [character(len=80) :: &
      'NAME                                                                            ', &
      '   tui_log(1) - [M_boxes] display a file or stdin in a TUI pager with search    ', &
      '                                                                                ', &
      'SYNOPSIS                                                                        ', &
      '   tui_log [FILE...] [--title "TITLE"] [--wrap F] [--line N] [--search "PAT"]   ', &
      '                                                                                ', &
      'DESCRIPTION                                                                     ', &
      '   Displays one or more files (or stdin if no files are given or "-" is passed) ', &
      '   inside a full-screen M_boxes textlog_t widget with less(1)/more(1) key       ', &
      '   bindings, mouse wheel/scrollbar dragging, and "/" incremental search.        ', &
      '                                                                                ', &
      'OPTIONS                                                                         ', &
      '   FILE...            Input file(s) to view. Reads stdin if omitted or "-".     ', &
      '   --title, -t STR    Window title displayed on the top border.                 ', &
      '   --wrap, -w         Wrap long lines at word boundaries (default: F).          ', &
      '   --line, -l N       Start scrolled to line number N (1-based).                ', &
      '   --end, -e          Start scrolled to the bottom of the text (like tail).     ', &
      '   --search, -s PAT   Pre-populate search query and jump to first match.        ', &
      '                                                                                ', &
      'CONTROLS                                                                        ', &
      '   j / k / Up / Down       Scroll down / up one line                            ', &
      '   f / Space / PgDn        Scroll down one page                                 ', &
      '   b / PgUp                Scroll up one page                                   ', &
      '   d / u                   Scroll half-page down / up                           ', &
      '   g / Home, G / End       Jump to top / bottom                                 ', &
      '   Left / Right            Pan horizontally (when --wrap is F)                  ', &
      '   / or ?                  Incremental forward / backward search                ', &
      '   n / N                   Jump to next / previous search match                 ', &
      '   Ctrl+L                  Toggle monochrome / color mode                       ', &
      '   Ctrl+S                  Save ANSI screenshot (tui_capture_001.ansi)          ', &
      '   q / Esc / Ctrl+Q        Quit viewer                                          ', &
      '                                                                                ', &
      'EXAMPLES                                                                        ', &
      '   tui_log README.tui                                                           ', &
      '   tui_log --wrap --search "M_CLI2" M_CLI2.F90                                  ', &
      '   git log -n 50 --oneline | tui_log --title "Recent Commits"                   ', &
      '' ]

   call set_args( &
      ' --title:t " " '  // &
      ' --wrap:w F '     // &
      ' --line:l 1 '     // &
      ' --end:e F '      // &
      ' --search:s " "',    &
      help_text=help_text)

   wrap_lines = lget('wrap')
   follow_end = lget('end')
   start_line = iget('line')
   search_str = trim(sget('search'))

   if (specified('title') .and. len_trim(sget('title')) > 0) then
      title_str = trim(sget('title'))
   else if (size(unnamed).eq. 0)then
      title_str = 'stdin'
   else if (size(unnamed) == 1 .and. trim(unnamed(1)) /= '-') then
      title_str = trim(unnamed(1))
   else if (size(unnamed) > 1) then
      title_str = trim(unnamed(1)) // ' (+more)'
   else
      title_str = 'stdin'
   end if

   call get_term_size_wrapper(tr, tc)
   app%term_rows = tr
   app%term_cols = tc
   app%on_resize => on_log_resize
   app%on_key    => on_log_key

   call viewer%init(row=1, col=1, width=tc, height=max(4, tr - 1), &
      title=title_str, word_wrap=wrap_lines, id='log_view')
   call app%add_widget(viewer)

   call status_bar%init(row=tr, col=1, width=tc, height=1, title='', &
      text=' j/k:Line  f/b:Page  g/G:Top/End  /:Search  n/N:Next/Prev  q:Quit', &
      fg_color=global_theme%bar_fg, borderless=.true., word_wrap=.false., id='status')
   status_bar%bg_color    = global_theme%bar_bg
   status_bar%inverse_bar = .false.
   call app%add_widget(status_bar)

   ! Load lines from stdin or listed file(s)
   if (size(unnamed) == 0) then
      call load_stream(stdin)
   else
      do i = 1, size(unnamed)
         fname = trim(unnamed(i))
         if (size(unnamed) > 1) then
            call app%log_append('log_view', '=== ' // fname // ' ===')
         end if
         if (fname == '-') then
            call load_stream(stdin)
         else
            open(newunit=lun, file=fname, status='old', action='read', iostat=ios)
            if (ios /= 0) then
               write(stderr, '(A)') '<ERROR>*tui_log* cannot open file: ' // fname
               stop 1
            end if
            call load_stream(lun)
            close(lun)
         end if
      end do
   end if

   ! Apply initial scroll position or search query
   call configure_initial_view(start_line, follow_end, search_str)

   call app%set_focus(app%find_idx('log_view'))
   call app%run_loop()

contains

   subroutine get_term_size_wrapper(rows, cols)
      integer, intent(out) :: rows, cols
      integer(c_int)       :: r, c
      call get_term_size(r, c)
      rows = merge(int(r), 24, r > 0)
      cols = merge(int(c), 80, c > 0)
   end subroutine get_term_size_wrapper

   subroutine on_log_resize(rows, cols)
      integer, intent(in) :: rows, cols
      integer             :: vidx, sidx
      vidx = app%find_idx('log_view')
      if (vidx > 0) then
         app%widgets(vidx)%item%row    = 1
         app%widgets(vidx)%item%col    = 1
         app%widgets(vidx)%item%width  = max(10, cols)
         app%widgets(vidx)%item%height = max(4, rows - 1)
      end if
      sidx = app%find_idx('status')
      if (sidx > 0) then
         app%widgets(sidx)%item%row   = max(2, rows)
         app%widgets(sidx)%item%col   = 1
         app%widgets(sidx)%item%width = max(10, cols)
      end if
   end subroutine on_log_resize

   subroutine on_log_key(key_code, handled)
      integer, intent(in)  :: key_code
      logical, intent(out) :: handled
      handled = .false.
      if (key_code == ichar('q') .or. key_code == ichar('Q')) then
         call app%quit()
         handled = .true.
      end if
   end subroutine on_log_key

   subroutine load_stream(lun)
      integer, intent(in)           :: lun
      character(len=:), allocatable :: line
      integer                       :: ier
      do
         ier = read_unbounded_line(lun, line)
         if (ier /= 0 .and. len(line) == 0) exit
         call app%log_append('log_view', line)
         if (ier /= 0) exit
      end do
   end subroutine load_stream

   function read_unbounded_line(lun, line) result(ier)
      integer, intent(in)                        :: lun
      character(len=:), allocatable, intent(out) :: line
      integer                                    :: ier, isize
      character(len=1024)                        :: buf
      line = ''
      do
         read(lun, pad='yes', iostat=ier, fmt='(A)', advance='no', size=isize) buf
         if (isize > 0) line = line // buf(:isize)
         if (is_iostat_eor(ier)) then
            ier = 0
            exit
         else if (is_iostat_end(ier)) then
            if (len(line) > 0) ier = 0
            exit
         else if (ier /= 0) then
            exit
         end if
      end do
   end function read_unbounded_line

   subroutine configure_initial_view(line_no, at_end, query)
      integer, intent(in)          :: line_no
      logical, intent(in)          :: at_end
      character(len=*), intent(in) :: query
      integer                      :: vidx, vis_rows, total_l

      vidx = app%find_idx('log_view')
      if (vidx <= 0) return

      select type (tl => app%widgets(vidx)%item)
       type is (textlog_t)
         if (.not. allocated(tl%lines)) return
         total_l  = size(tl%lines)
         vis_rows = max(1, tl%height - 2)

         if (at_end) then
            tl%scroll_offset = max(0, total_l - vis_rows)
         else
            tl%scroll_offset = max(0, min(max(0, total_l - vis_rows), line_no - 1))
         end if

         if (len_trim(query) > 0) then
            tl%search_query    = utf8_to_ucs4(trim(query))
            tl%search_backward = .false.
            call tl%search_next(reverse=.false., inclusive=.true.)
         end if
      end select
   end subroutine configure_initial_view

end program tui_log
