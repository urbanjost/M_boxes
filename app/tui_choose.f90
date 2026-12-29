module M_tui_choose_mod
   use M_boxes
   implicit none
   private
   public :: choosegrid_t, cg_search_next, cg_ensure_visible
   public :: cg_app, cg_accepted, on_ch_accept, on_ch_cancel

   type(screen_t), target, save :: cg_app
   logical, save                :: cg_accepted = .false.

   type, extends(widget_t) :: choosegrid_t
      type(ucs4_item_t), allocatable           :: items(:)
      logical, allocatable                     :: checked(:)
      integer                                  :: selected        = 1
      integer                                  :: scroll_offset   = 0
      integer                                  :: req_cols        = 0
      integer                                  :: n_cols          = 1
      integer                                  :: n_rows          = 1
      integer                                  :: col_width       = 20
      logical                                  :: multi           = .false.
      logical                                  :: dragging        = .false.
      logical                                  :: searching       = .false.
      logical                                  :: search_backward = .false.
      character(kind=ucs4, len=:), allocatable :: search_query
      procedure(button_callback_iface), pointer, nopass :: on_done => null()
   contains
      procedure :: compute_grid   => cg_compute_grid
      procedure :: ensure_visible => cg_ensure_visible
      procedure :: handle_key     => cg_handle_key
      procedure :: handle_mouse   => cg_handle_mouse
      procedure :: draw           => cg_draw
   end type choosegrid_t

contains

   subroutine on_ch_accept()
      cg_accepted = .true.
      call cg_app%quit()
   end subroutine on_ch_accept

   subroutine on_ch_cancel()
      cg_accepted = .false.
      call cg_app%quit()
   end subroutine on_ch_cancel

   subroutine cg_compute_grid(this)
      class(choosegrid_t), intent(inout) :: this
      integer                            :: n, vis_rows, inner_w, i, max_len, cell_w

      if (.not. allocated(this%items)) then
         this%n_cols = 1; this%n_rows = 1; this%col_width = max(8, this%width - 4)
         return
      end if
      n = size(this%items)
      if (n <= 0) then
         this%n_cols = 1; this%n_rows = 1; this%col_width = max(8, this%width - 4)
         return
      end if

      vis_rows = max(1, this%height - 2)
      inner_w  = max(8, this%width - 4)

      max_len = 4
      do i = 1, n
         max_len = max(max_len, len(this%items(i)%text))
      end do
      ! Cell layout: [▸][glyph][space][text][2-space gutter]
      cell_w = max_len + 5

      if (this%req_cols > 0) then
         this%n_cols = max(1, min(n, this%req_cols))
      else if (n <= vis_rows) then
         this%n_cols = 1
      else
         ! Multi-column ls(1)-style layout when single column exceeds screen height
         this%n_cols = max(1, min(n, (inner_w + 2) / max(8, cell_w)))
      end if

      this%n_rows    = max(1, (n + this%n_cols - 1) / this%n_cols)
      this%col_width = max(6, inner_w / this%n_cols)
   end subroutine cg_compute_grid

   subroutine cg_ensure_visible(this)
      class(choosegrid_t), intent(inout) :: this
      integer                            :: vis_rows, max_scr, sel_row

      call this%compute_grid()
      vis_rows = max(1, this%height - 2)
      max_scr  = max(0, this%n_rows - vis_rows)
      sel_row  = mod(this%selected - 1, this%n_rows) + 1

      if (sel_row <= this%scroll_offset) then
         this%scroll_offset = max(0, sel_row - 1)
      else if (sel_row > this%scroll_offset + vis_rows) then
         this%scroll_offset = sel_row - vis_rows
      end if
      this%scroll_offset = max(0, min(max_scr, this%scroll_offset))
   end subroutine cg_ensure_visible

   pure function to_lower_u4(ch) result(out)
      character(kind=ucs4, len=1), intent(in) :: ch
      character(kind=ucs4, len=1)             :: out
      integer                                 :: cp
      cp  = ichar(ch)
      out = merge(char(cp + 32, kind=ucs4), ch, cp >= 65 .and. cp <= 90)
   end function to_lower_u4

   pure integer function index_nocase_u4(haystack, needle) result(pos)
      character(kind=ucs4, len=*), intent(in) :: haystack, needle
      integer                                 :: nh, nn, i, j
      logical                                 :: match
      pos = 0
      nh  = len(haystack); nn = len(needle)
      if (nn == 0 .or. nn > nh) return
      do i = 1, nh - nn + 1
         match = .true.
         do j = 1, nn
            if (to_lower_u4(haystack(i+j-1:i+j-1)) /= to_lower_u4(needle(j:j))) then
               match = .false.; exit
            end if
         end do
         if (match) then
            pos = i; return
         end if
      end do
   end function index_nocase_u4

   subroutine cg_search_next(this, reverse, inclusive)
      class(choosegrid_t), intent(inout) :: this
      logical, intent(in)                :: reverse, inclusive
      integer                            :: n, step, k, idx
      if (.not. allocated(this%items) .or. .not. allocated(this%search_query)) return
      if (len(this%search_query) == 0) return
      n    = size(this%items)
      step = merge(-1, 1, reverse)
      do k = 0, n - 1
         if (k == 0 .and. .not. inclusive) cycle
         idx = mod(this%selected - 1 + k * step + n * n, n) + 1
         if (index_nocase_u4(this%items(idx)%text, this%search_query) > 0) then
            this%selected = idx
            call this%ensure_visible()
            return
         end if
      end do
   end subroutine cg_search_next

   subroutine cg_handle_key(this, key_code, handled)
      class(choosegrid_t), intent(inout) :: this
      integer, intent(in)                :: key_code
      logical, intent(out)               :: handled
      integer                            :: n, vis_rows, half_page, qlen, cur_r, cur_c, target_idx

      handled = .false.
      if (.not. allocated(this%items)) return
      n = size(this%items)
      if (n == 0) return

      call this%compute_grid()
      vis_rows  = max(1, this%height - 2)
      half_page = max(1, vis_rows / 2)

      if (this%searching) then
         handled = .true.
         if (.not. allocated(this%search_query)) this%search_query = ucs4_""
         qlen = len(this%search_query)
         if (key_code == KEY_ESC) then
            this%searching    = .false.
            this%search_query = ucs4_""
         else if (key_code == KEY_ENTER) then
            this%searching = .false.
            call cg_search_next(this, reverse=this%search_backward, inclusive=.true.)
         else if (key_code == 127 .or. key_code == 8) then
            if (qlen > 0) then
               this%search_query = this%search_query(1:qlen-1)
               call cg_search_next(this, reverse=this%search_backward, inclusive=.true.)
            else
               this%searching = .false.
            end if
         else if (key_code >= 32 .and. key_code /= 127) then
            this%search_query = this%search_query // char(key_code, kind=ucs4)
            call cg_search_next(this, reverse=this%search_backward, inclusive=.true.)
         end if
         return
      end if

      cur_c = (this%selected - 1) / this%n_rows + 1
      cur_r = mod(this%selected - 1, this%n_rows) + 1

      select case (key_code)
       case (KEY_DOWN, ichar('j'), ichar('J'), ichar('e'), 5)
         this%selected = min(n, this%selected + 1)
         handled = .true.
       case (KEY_UP, ichar('k'), ichar('K'), ichar('y'), 25)
         this%selected = max(1, this%selected - 1)
         handled = .true.
       case (KEY_RIGHT, ichar('l'))
         if (this%n_cols > 1) then
            target_idx = cur_c * this%n_rows + cur_r
            if (target_idx <= n) then
               this%selected = target_idx
            else if (cur_c < this%n_cols) then
               this%selected = n
            end if
            handled = .true.
         end if
       case (KEY_LEFT, ichar('h'))
         if (this%n_cols > 1 .and. cur_c > 1) then
            this%selected = max(1, (cur_c - 2) * this%n_rows + cur_r)
            handled = .true.
         end if
       case (KEY_PGDN, ichar('f'), ichar('F'), 6)
         this%selected = min(n, this%selected + vis_rows)
         handled = .true.
       case (KEY_PGUP, ichar('b'), ichar('B'), 2)
         this%selected = max(1, this%selected - vis_rows)
         handled = .true.
       case (ichar('d'), ichar('D'), 4)
         this%selected = min(n, this%selected + half_page)
         handled = .true.
       case (ichar('u'), ichar('U'), 21)
         this%selected = max(1, this%selected - half_page)
         handled = .true.
       case (KEY_HOME, ichar('g'))
         this%selected = 1
         handled = .true.
       case (KEY_END, ichar('G'))
         this%selected = n
         handled = .true.
       case (KEY_SPACE)
         if (this%multi) then
            this%checked(this%selected) = .not. this%checked(this%selected)
         else
            if (associated(this%on_done)) call this%on_done()
         end if
         handled = .true.
       case (KEY_ENTER)
         if (associated(this%on_done)) call this%on_done()
         handled = .true.
       case (ichar('/'))
         this%searching       = .true.
         this%search_backward = .false.
         this%search_query    = ucs4_""
         handled = .true.
       case (ichar('?'))
         this%searching       = .true.
         this%search_backward = .true.
         this%search_query    = ucs4_""
         handled = .true.
       case (ichar('n'))
         call cg_search_next(this, reverse=this%search_backward, inclusive=.false.)
         handled = .true.
       case (ichar('N'))
         call cg_search_next(this, reverse=(.not. this%search_backward), inclusive=.false.)
         handled = .true.
      end select

      if (handled) call this%ensure_visible()
   end subroutine cg_handle_key

   subroutine cg_handle_mouse(this, mev, handled)
      class(choosegrid_t), intent(inout) :: this
      type(mouse_event_t), intent(in)    :: mev
      logical, intent(out)               :: handled
      integer                            :: vis_rows, max_scr, row_hit, col_hit, idx, track_col, rel_r
      handled = .false.
      if (.not. allocated(this%items)) return
      call this%compute_grid()
      vis_rows = max(1, this%height - 2)
      max_scr = max(0, this%n_rows - vis_rows)
      track_col = this%col + this%width - 2
      if (.not. mev%pressed) then
         if (this%dragging) then
            this%dragging = .false.
            handled = .true.
         end if
         return
      end if
      if (mev%button == 64) then
         this%scroll_offset = max(0, this%scroll_offset - 1)
         this%selected = max(1, this%selected - 1)
         handled = .true.
      else if (mev%button == 65) then
         this%scroll_offset = min(max_scr, this%scroll_offset + 1)
         this%selected = min(size(this%items), this%selected + 1)
         handled = .true.
         else if (max_scr > 0 .and. ((mev%button == 0 .and. mev%col == track_col) .or. &
            (mev%button == 32 .and. this%dragging))) then
         this%dragging = .true.
         rel_r = max(1, min(vis_rows, mev%row - this%row))
         this%scroll_offset = merge(nint(real(rel_r - 1) / real(vis_rows - 1) * real(max_scr)), 0, vis_rows > 1)
         this%scroll_offset = max(0, min(max_scr, this%scroll_offset))
         handled = .true.
      else if (mev%button == 0) then
         row_hit = mev%row - this%row
         if (row_hit >= 1 .and. row_hit <= vis_rows .and. &
            mev%col >= this%col + 1 .and. mev%col < track_col) then
            col_hit = min(this%n_cols, max(1, (mev%col - (this%col + 1)) / max(1, this%col_width) + 1))
            idx = (col_hit - 1) * this%n_rows + (this%scroll_offset + row_hit)
            if (idx >= 1 .and. idx <= size(this%items)) then
               if (this%selected == idx) then
                  if (this%multi) then
                     this%checked(idx) = .not. this%checked(idx)
                  else
                     if (associated(this%on_done)) call this%on_done()
                  end if
               else
                  this%selected = idx
               end if
               handled = .true.
            end if
         end if
      end if
   end subroutine cg_handle_mouse

   subroutine cg_draw(this, buf)
      class(choosegrid_t), intent(in)          :: this
      type(screen_buf_t), intent(inout)        :: buf
      integer                                  :: vis_rows, i, c, r_idx, idx, total, thumb_r, fg
      integer                                  :: cell_c, cell_w, max_c
      logical                                  :: is_sel
      character(kind=ucs4, len=1)              :: glyph, pfx
      character(kind=ucs4, len=:), allocatable :: line_txt, prompt_txt
      call this%draw_border(buf)
      vis_rows = this%height - 2
      if (vis_rows <= 0 .or. this%width <= 8) return
      if (.not. allocated(this%items)) return
      total = size(this%items)
      do i = 1, vis_rows
         r_idx = this%scroll_offset + i
         if (r_idx > this%n_rows) exit
         do c = 1, this%n_cols
            idx = (c - 1) * this%n_rows + r_idx
            if (idx > total) exit
            is_sel = (idx == this%selected)
            cell_c = this%col + 1 + (c - 1) * this%col_width
            cell_w = min(this%col_width, (this%col + this%width - 2) - cell_c)
            if (cell_w <= 3) cycle

             if (this%multi) then
                glyph = merge(char(int(z'2611'), ucs4), char(int(z'2610'), ucs4), this%checked(idx))
                fg = merge(global_theme%ok_fg, this%fg_color, this%checked(idx))
             else
                glyph = merge(char(int(z'25C9'), ucs4), char(int(z'25CB'), ucs4), is_sel)
                fg = this%fg_color
             end if
             if (is_sel) fg = global_theme%focus_fg
             line_txt = glyph // ucs4_" " // this%items(idx)%text
             max_c = min(len(line_txt), cell_w - 2)
             call buf%put_string(this%row + i, cell_c, repeat(ucs4_" ", cell_w), &
                fg=fg, bg=this%bg_color, inverse=is_sel)
             if (is_sel) then
                call buf%put_char(this%row + i, cell_c, char(int(z'25B8'), ucs4), &
                   fg=global_theme%focus_fg, bg=this%bg_color, bold=.true., inverse=.true.)
             end if
             call buf%put_string(this%row + i, cell_c + 1, line_txt(1:max_c), &
                fg=fg, bg=this%bg_color, bold=is_sel, inverse=is_sel)
          end do
       end do
       if (this%n_rows > vis_rows) then
          do i = 1, vis_rows
             call buf%put_char(this%row + i, this%col + this%width - 2, char(int(z'2502'), ucs4), &
                fg=this%fg_color, bg=this%bg_color)
          end do
          thumb_r = 1 + nint(real(this%scroll_offset) / real(this%n_rows - vis_rows) * (vis_rows - 1))
          call buf%put_char(this%row + thumb_r, this%col + this%width - 2, char(int(z'2588'), ucs4), &
             fg=global_theme%focus_fg, bg=this%bg_color, bold=.true.)
       end if
       if (this%searching .and. this%width > 8) then
          pfx = merge(ucs4_"?", ucs4_"/", this%search_backward)
          prompt_txt = ucs4_" " // pfx // this%search_query // ucs4_"_ "
          if (len(prompt_txt) > this%width - 4) prompt_txt = prompt_txt(1:this%width-4)
          call buf%put_string(this%row + this%height - 1, this%col + 2, prompt_txt, &
             fg=global_theme%focus_fg, bg=this%bg_color, bold=.true., inverse=.true.)
       end if

   end subroutine cg_draw
end module M_tui_choose_mod

program tui_choose
   use, intrinsic :: iso_fortran_env, only : stdin => input_unit, stdout => output_unit, stderr => error_unit
   use, intrinsic :: iso_c_binding, only : c_int
   use M_CLI2, only : set_args, sget, lget, iget, unnamed
   use M_boxes
   use M_tui_choose_mod
   implicit none
   type(textbox_t)               :: prompt_lbl, status_bar
   type(choosegrid_t)            :: cgrid
   type(button_t)                :: btn_ok, btn_can
   character(len=:), allocatable :: prompt_str, search_str
   logical                       :: multi_mode
   integer                       :: tr, tc, n_items
   character(len=*), parameter   :: help_text(*) = [character(len=80) :: &
      'NAME                                                                         ', &
      ' tui_choose(1) - [M_boxes] interactive single- or multi-choice TUI selector  ', &
      '                                                                             ', &
      'SYNOPSIS                                                                     ', &
      ' tui_choose [OPTION...] [--prompt "PROMPT"] [--multi F] [--columns N]        ', &
      ' [--limit N] [--selected N] [--search "PAT"]                                 ', &
      '                                                                             ', &
      'DESCRIPTION                                                                  ', &
      ' Presents a list of choices passed on the command line (or read one per line ', &
      ' from stdin if no positional arguments are given) and writes the selected    ', &
      ' item(s) to stdout. Automatically arranges items into multiple columns like  ', &
      ' ls(1) when a single column would exceed the current terminal height.        ', &
      '                                                                             ', &
      'OPTIONS                                                                      ', &
      ' OPTION... Choice strings (reads stdin lines if omitted).                    ', &
      ' --prompt, -p STR Header prompt text (default: "Select an option:").         ', &
      ' --multi, -m Allow toggling multiple selections with Space.                  ', &
      ' --columns, -c N Force N display columns (default: 0 = auto multi- column).  ', &
      ' --limit, -l N Maximum items to print in --multi mode (0 = unlimited).       ', &
      ' --selected, -i N Initial 1-based highlighted item index (default: 1).       ', &
      ' --search, -s PAT Initial search pattern to jump to matching choice.         ', &
      '                                                                             ', &
      'CONTROLS                                                                     ', &
      ' Up / Down / j / k / e / y Move selection up / down within column            ', &
      ' Left / Right / h / l Move selection across columns                          ', &
      ' PgUp / PgDn / f / b Scroll menu list up / down by one page                  ', &
      ' d / u / Ctrl+D / Ctrl+U Scroll menu list half-page down / up                ', &
      ' g / Home, G / End Jump to first / last choice                               ', &
      ' Space Toggle checkbox (in --multi) or select                                ', &
      ' Enter / [ Select ] Confirm selection and print to stdout                    ', &
      ' / or ? Incremental search (n/N for next/prev)                               ', &
      ' Esc / Ctrl+Q / q / [ Cancel ] Abort with exit status 1                      ', &
      '                                                                             ', &
      'EXAMPLES                                                                     ', &
      ' COLOR=$(tui_choose -p "Pick color:" "red" "green" "blue")                   ', &
      ' FILES=$(ls *.f90 | tui_choose --multi -p "Select Fortran files:")           ', &
      '' ]
   call set_args( &
      ' --prompt:p "Select an option:" ' // &
      ' --multi:m F ' // &
      ' --columns:c 0 ' // &
      ' --limit:l 0 ' // &
      ' --selected:i 1 ' // &
      ' --search:s " "', &
      help_text=help_text)
   prompt_str = trim(sget('prompt'))
   multi_mode = lget('multi')
   search_str = trim(sget('search'))
   cg_accepted = .false.
   call load_choices(cgrid%items)
   n_items = 0
   if (allocated(cgrid%items)) n_items = size(cgrid%items)
   if (n_items == 0) then
      write(stderr, '(A)') '/tui_choose/ no choices provided on command line or stdin'
      stop 2
   end if
   allocate(cgrid%checked(n_items))
   cgrid%checked = .false.
   cgrid%multi = multi_mode
   cgrid%req_cols = max(0, iget('columns'))
   cgrid%selected = max(1, min(n_items, iget('selected')))
   call get_term_size_wrapper(tr, tc)
   cg_app%term_rows = tr
   cg_app%term_cols = tc
   cg_app%on_resize => on_choose_resize
   cg_app%on_key => on_choose_key
    call prompt_lbl%init(row=1, col=2, width=max(24, tc - 3), title='', height=1, &
       text=prompt_str, fg_color=global_theme%value_fg, borderless=.true., id='ch_prompt')
    call cg_app%add_widget(prompt_lbl)
    cg_app%widgets(size(cg_app%widgets))%item%bg_color = global_theme%canvas_bg

   cgrid%row = 2
   cgrid%col = 2
   cgrid%width = max(24, tc - 3)
   cgrid%height = max(5, tr - 5)
   if (multi_mode) then
      cgrid%title = utf8_to_ucs4('Choices (Space=Toggle, Enter=Done)')
   else
      cgrid%title = utf8_to_ucs4('Choices (Enter/Space=Select)')
   end if
   cgrid%focusable = .true.
   cgrid%tab_stop = .true.
   cgrid%id = utf8_to_ucs4('ch_list')
   cgrid%on_done => on_ch_accept
   call cg_app%add_widget(cgrid)
   call btn_ok%init(row=tr - 3, col=2, width=14, label='Select', &
      on_click=on_ch_accept, fg_color=COLOR_GREEN, id='ch_ok')
   call cg_app%add_widget(btn_ok)
   call btn_can%init(row=tr - 3, col=18, width=14, label='Cancel', &
      on_click=on_ch_cancel, fg_color=COLOR_RED, id='ch_can')
   call cg_app%add_widget(btn_can)
    call status_bar%init(row=tr, col=1, width=tc, height=1, title='', &
       text=' Arrows/hjkl:Move PgUp/PgDn:Page g/G:Top/End /:Search Enter:Accept q/Esc:Cancel', &
       fg_color=global_theme%bar_fg, borderless=.true., word_wrap=.false., id='ch_status')
    status_bar%bg_color = global_theme%bar_bg
    status_bar%inverse_bar = .false.
    call cg_app%add_widget(status_bar)
   call on_choose_resize(tr, tc)
   if (len_trim(search_str) > 0) then
      call apply_initial_search(search_str)
   end if
   call cg_app%set_focus(cg_app%find_idx('ch_list'))
   call cg_app%run_loop()
   if (.not. cg_accepted) stop 1
   call emit_selected(multi_mode, iget('limit'))
contains

   subroutine get_term_size_wrapper(rows, cols)
      integer, intent(out) :: rows, cols
      integer(c_int)       :: r, c
      call get_term_size(r, c)
      rows = merge(int(r), 24, r > 0)
      cols = merge(int(c), 80, c > 0)
   end subroutine get_term_size_wrapper

   subroutine load_choices(items)
      type(ucs4_item_t), allocatable, intent(out) :: items(:)
      type(ucs4_item_t), allocatable              :: tmp(:)
      character(len=:), allocatable               :: line
      integer                                     :: i, n, cap, ier
      if (size(unnamed) > 0) then
         n = size(unnamed)
         allocate(items(n))
         do i = 1, n
            items(i)%text = utf8_to_ucs4(trim(unnamed(i)))
         end do
         return
      end if
      cap = 32
      n = 0
      allocate(items(cap))
      do
         ier = read_unbounded_line(stdin, line)
         if (ier /= 0 .and. len(line) == 0) exit
         if (len_trim(line) > 0) then
            n = n + 1
            if (n > cap) then
               cap = cap * 2
               allocate(tmp(cap))
               tmp(1:n-1) = items(1:n-1)
               call move_alloc(tmp, items)
            end if
            items(n)%text = utf8_to_ucs4(trim(line))
         end if
         if (ier /= 0) exit
      end do
      if (n == 0) then
         deallocate(items)
         allocate(items(0))
      else
         allocate(tmp(n))
         tmp(1:n) = items(1:n)
         call move_alloc(tmp, items)
      end if
   end subroutine load_choices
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

   subroutine on_choose_resize(rows, cols)
      integer, intent(in) :: rows, cols
      integer             :: pidx, lidx, okidx, canidx, sidx, list_h, btn_r, w_box
      w_box = max(24, cols - 3)
      list_h = max(4, rows - 5)
      btn_r = 2 + list_h
      pidx = cg_app%find_idx('ch_prompt')
      if (pidx > 0) cg_app%widgets(pidx)%item%width = w_box
      lidx = cg_app%find_idx('ch_list')
      if (lidx > 0) then
         cg_app%widgets(lidx)%item%width = w_box
         cg_app%widgets(lidx)%item%height = list_h
         select type (cg => cg_app%widgets(lidx)%item)
          type is (choosegrid_t)
            call cg%ensure_visible()
         end select
      end if
      okidx = cg_app%find_idx('ch_ok')
      if (okidx > 0) cg_app%widgets(okidx)%item%row = btn_r
      canidx = cg_app%find_idx('ch_can')
      if (canidx > 0) cg_app%widgets(canidx)%item%row = btn_r
      sidx = cg_app%find_idx('ch_status')
      if (sidx > 0) then
         cg_app%widgets(sidx)%item%row = max(2, rows)
         cg_app%widgets(sidx)%item%width = max(10, cols)
      end if
   end subroutine on_choose_resize

   subroutine on_choose_key(key_code, handled)
      integer, intent(in)  :: key_code
      logical, intent(out) :: handled
      handled = .false.
      if (key_code == ichar('q') .or. key_code == ichar('Q')) then
         cg_accepted = .false.
         call cg_app%quit()
         handled = .true.
      end if
   end subroutine on_choose_key

   subroutine apply_initial_search(query)
      character(len=*), intent(in) :: query
      integer                      :: idx
      idx = cg_app%find_idx('ch_list')
      if (idx <= 0) return
      select type (cg => cg_app%widgets(idx)%item)
       type is (choosegrid_t)
         cg%search_query = utf8_to_ucs4(trim(query))
         cg%search_backward = .false.
         call cg_search_next(cg, reverse=.false., inclusive=.true.)
      end select
   end subroutine apply_initial_search

   subroutine emit_selected(is_multi, max_out)
      logical, intent(in) :: is_multi
      integer, intent(in) :: max_out
      integer             :: idx, k, printed
      idx = cg_app%find_idx('ch_list')
      if (idx <= 0) return
      select type (cg => cg_app%widgets(idx)%item)
       type is (choosegrid_t)
         if (.not. is_multi) then
            write(stdout, '(A)') ucs4_to_utf8(cg%items(cg%selected)%text)
         else
            printed = 0
            do k = 1, size(cg%items)
               if (cg%checked(k)) then
                  write(stdout, '(A)') ucs4_to_utf8(cg%items(k)%text)
                  printed = printed + 1
                  if (max_out > 0 .and. printed >= max_out) exit
               end if
            end do
            if (printed == 0) then
               write(stdout, '(A)') ucs4_to_utf8(cg%items(cg%selected)%text)
            end if
         end if
      end select
   end subroutine emit_selected

end program tui_choose
