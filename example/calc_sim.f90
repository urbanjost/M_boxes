! *A complete clickable pocket-calculator simulator (|example/
! calc_sim.f90|)* built with |M_boxes|. It uses |button_t| grids for mouse
! and keyboard clicks (|0–9|, |+|, |-|, |*|, |/|, |.|, |=|, |C|), a right-
! aligned |textbox_t| LCD readout, and a |textlog_t| history tape. 
!
program calc_sim
   use, intrinsic :: iso_fortran_env, only: real64
   use M_boxes
   implicit none

   abstract interface
      subroutine calc_cb_iface()
      end subroutine calc_cb_iface
   end interface

   type(screen_t), target :: app
   type(textbox_t) :: display_box, title_box
   type(textlog_t) :: tape_box

   ! Calculator state
   character(len=32) :: disp_str   = "0"
   real(real64)      :: acc_val    = 0.0_real64
   character(len=1)  :: pending_op = " "
   logical           :: new_entry  = .true.

   ! Header & LCD Readout
   call title_box%init(row=2, col=3, width=32, height=1, &
      title="", text="FORTRAN TUI CALCULATOR", fg_color=COLOR_CYAN, borderless=.true.)
   call app%add_widget(title_box)

   call display_box%init(row=3, col=3, width=31, height=3, &
      title="Display", text=format_display("0"), fg_color=COLOR_GREEN, id="display")
   call app%add_widget(display_box)

   ! 4x4 Keypad Grid (Row 1: 7 8 9 /)
   call add_key(7,  3, "7", on_7)
   call add_key(7, 11, "8", on_8)
   call add_key(7, 19, "9", on_9)
   call add_key(7, 27, "/", on_div, COLOR_YELLOW)

   ! Row 2: 4 5 6 *
   call add_key(10,  3, "4", on_4)
   call add_key(10, 11, "5", on_5)
   call add_key(10, 19, "6", on_6)
   call add_key(10, 27, "*", on_mul, COLOR_YELLOW)

   ! Row 3: 1 2 3 -
   call add_key(13,  3, "1", on_1)
   call add_key(13, 11, "2", on_2)
   call add_key(13, 19, "3", on_3)
   call add_key(13, 27, "-", on_sub, COLOR_YELLOW)

   ! Row 4: C 0 . +
   call add_key(16,  3, "C", on_clr, COLOR_RED)
   call add_key(16, 11, "0", on_0)
   call add_key(16, 19, ".", on_dot)
   call add_key(16, 27, "+", on_add, COLOR_YELLOW)

   ! Row 5: Wide [=] and [Quit] buttons
   call add_wide_key(19,  3, 15, "=",    on_eq,   COLOR_GREEN)
   call add_wide_key(19, 19, 15, "Quit", on_quit, COLOR_RED)

   ! Side Panel: Paper Tape Log
   call tape_box%init(row=3, col=36, width=32, height=19, &
      title="History Tape", fg_color=COLOR_WHITE, id="tape")
   call app%add_widget(tape_box)
   call app%log_append("tape", "Click buttons or use Tab+Enter.")
   call app%log_append("tape", "Press Esc or Ctrl+Q to exit.")

   call app%run_loop()

contains

   subroutine add_key(r, c, lbl, cb, color)
      integer, intent(in) :: r, c
      character(len=*), intent(in) :: lbl
      procedure(calc_cb_iface) :: cb
      integer, intent(in), optional :: color
      type(button_t) :: btn
      integer :: fg

      fg = COLOR_WHITE
      if (present(color)) fg = color
      call btn%init(row=r, col=c, width=7, label=lbl, on_click=cb, fg_color=fg, id="btn_"//lbl)
      call app%add_widget(btn)
   end subroutine add_key

   subroutine add_wide_key(r, c, w, lbl, cb, color)
      integer, intent(in) :: r, c, w
      character(len=*), intent(in) :: lbl
      procedure(calc_cb_iface) :: cb
      integer, intent(in) :: color
      type(button_t) :: btn

      call btn%init(row=r, col=c, width=w, label=lbl, on_click=cb, fg_color=color, id="btn_"//lbl)
      call app%add_widget(btn)
   end subroutine add_wide_key

   function format_display(raw) result(padded)
      character(len=*), intent(in) :: raw
      character(len=27) :: padded
      character(len=:), allocatable :: trimmed
      integer :: n

      trimmed = trim(adjustl(raw))
      n = len(trimmed)
      if (n >= 27) then
         padded = trimmed(n-26:n)
      else
         padded = repeat(" ", 27 - n) // trimmed
      end if
   end function format_display

   subroutine update_display(str)
      character(len=*), intent(in) :: str
      integer :: idx

      disp_str = str
      idx = app%find_idx("display")
      if (idx > 0) then
         select type (w => app%widgets(idx)%item)
         type is (textbox_t)
            call w%set_text(format_display(disp_str))
         end select
      end if
   end subroutine update_display

   subroutine press_digit(d)
      character(len=1), intent(in) :: d
      character(len=:), allocatable :: cur

      if (new_entry .or. trim(disp_str) == "0" .or. trim(disp_str) == "Error") then
         disp_str = d
         new_entry = .false.
      else
         cur = trim(disp_str)
         if (len(cur) < 20) disp_str = cur // d
      end if
      call update_display(disp_str)
   end subroutine press_digit

   subroutine press_dot()
      character(len=:), allocatable :: cur

      if (new_entry .or. trim(disp_str) == "Error") then
         disp_str = "0."
         new_entry = .false.
      else
         cur = trim(disp_str)
         if (index(cur, ".") == 0 .and. len(cur) < 20) then
            disp_str = cur // "."
         end if
      end if
      call update_display(disp_str)
   end subroutine press_dot

   subroutine press_op(op)
      character(len=1), intent(in) :: op
      real(real64) :: cur_val
      integer :: ios

      if (pending_op /= " " .and. .not. new_entry) then
         call evaluate()
      else
         read(disp_str, *, iostat=ios) cur_val
         if (ios == 0) acc_val = cur_val
      end if
      pending_op = op
      new_entry = .true.
   end subroutine press_op

   subroutine evaluate()
      real(real64) :: rhs, res
      integer :: ios
      character(len=64) :: res_buf
      character(len=128) :: log_line

      if (pending_op == " ") return

      read(disp_str, *, iostat=ios) rhs
      if (ios /= 0) rhs = 0.0_real64

      select case (pending_op)
      case ("+")
         res = acc_val + rhs
      case ("-")
         res = acc_val - rhs
      case ("*")
         res = acc_val * rhs
      case ("/")
         if (rhs == 0.0_real64) then
            call update_display("Error")
            call app%log_append("tape", "Error: Division by zero")
            acc_val = 0.0_real64
            pending_op = " "
            new_entry = .true.
            return
         end if
         res = acc_val / rhs
      case default
         res = rhs
      end select

      res_buf = format_number(res)
      write(log_line, '(A, 1X, A, 1X, A, " = ", A)') &
         trim(format_number(acc_val)), pending_op, trim(format_number(rhs)), trim(res_buf)
      call app%log_append("tape", trim(log_line))

      acc_val = res
      pending_op = " "
      new_entry = .true.
      call update_display(trim(res_buf))
   end subroutine evaluate

   function format_number(x) result(s)
      real(real64), intent(in) :: x
      character(len=32) :: s
      integer :: k

      if (abs(x) >= 1.0d12 .or. (abs(x) > 0.0d0 .and. abs(x) < 1.0d-6)) then
         write(s, '(ES14.6)') x
         s = adjustl(s)
      else
         write(s, '(F20.8)') x
         s = adjustl(s)
         ! Strip trailing zeros after decimal point
         if (index(s, ".") > 0) then
            k = len_trim(s)
            do while (k > 1 .and. s(k:k) == "0")
               s(k:k) = " "
               k = k - 1
            end do
            if (k > 1 .and. s(k:k) == ".") s(k:k) = " "
         end if
      end if
   end function format_number

   ! --- Button Callbacks ---
   subroutine on_0(); call press_digit("0"); end subroutine
   subroutine on_1(); call press_digit("1"); end subroutine
   subroutine on_2(); call press_digit("2"); end subroutine
   subroutine on_3(); call press_digit("3"); end subroutine
   subroutine on_4(); call press_digit("4"); end subroutine
   subroutine on_5(); call press_digit("5"); end subroutine
   subroutine on_6(); call press_digit("6"); end subroutine
   subroutine on_7(); call press_digit("7"); end subroutine
   subroutine on_8(); call press_digit("8"); end subroutine
   subroutine on_9(); call press_digit("9"); end subroutine
   subroutine on_dot(); call press_dot();    end subroutine

   subroutine on_add(); call press_op("+"); end subroutine
   subroutine on_sub(); call press_op("-"); end subroutine
   subroutine on_mul(); call press_op("*"); end subroutine
   subroutine on_div(); call press_op("/"); end subroutine
   subroutine on_eq();  call evaluate();    end subroutine

   subroutine on_clr()
      acc_val = 0.0_real64
      pending_op = " "
      new_entry = .true.
      call update_display("0")
   end subroutine on_clr

   subroutine on_quit()
      call app%quit()
   end subroutine on_quit

end program calc_sim
