program scalc
   use, intrinsic :: iso_fortran_env, only : wp => real64, int64
   use M_boxes
   implicit none

   type(screen_t), target :: app

   real(wp)          :: accumulator = 0.0_wp
   real(wp)          :: memory_val  = 0.0_wp
   character(len=16) :: pending_op  = ""
   logical           :: clear_next  = .true.
   integer           :: idx

   character(len=256), parameter :: calc_form(15) = [ character(len=256) :: &
      "# ╔══════════════════════════════════════════════════════════════╗", &
      "# ║ WORK-IN-PROGRESS: M_BOXES SCIENTIFIC CALCULATOR              ║", &
      "# ╚══════════════════════════════════════════════════════════════╝", &
      " Display: [0_____________________________________________________]", &
      " Angle: (o) DEG   ( ) RAD      Format: [Float | Sci | Hex | Bin v]", &
      " [ ] Inverse (2nd)             [x] Tape Log                       ", &
      " < MC_ > <  MR_ > <  M+_ > < _M- > < CE_ > < _AC_ >               ", &
      " < sin > <  cos > <  tan > < _ln > < log > < sqrt >               ", &
      " < x^y > <  1/x > <  x!_ > < _pi > < _e_ > < _+/- >               ", &
      " < _7_ > <  _8_ > <  _9_ > < __/ > < MOD > < _DEL >               ", &
      " < _4_ > <  _5_ > <  _6_ > < __* > < _(_ > < __)_ >               ", &
      " < _1_ > <  _2_ > <  _3_ > < __- > < ANS > < _%__ >               ", &
      " < _0_ > <  _._ > <  EXP > < __+ > < _=_ > < Quit >               ", &
      " Tape: [[ 2 rows ]]                                               ", &
      "#  [Tab] Focus  [Enter/Click] Press  [Ctrl+S] Capture  [Esc] Quit "  &
      ]

   call app%load_form(calc_form, start_row=1, start_col=3)
   call app%set_value("display", "0")

   ! Keep Display as a read-only readout so keyboard presses route to on_calc_key
   idx = app%find_idx("display")
   if (idx > 0) then
      app%widgets(idx)%item%focusable = .false.
      app%widgets(idx)%item%has_focus = .false.
   end if

   ! Focus '=' button initially
   idx = app%find_idx("=")
   if (idx > 0) call app%set_focus(idx)

   idx = app%find_idx("format")
   if (idx > 0) then
      select type (dd => app%widgets(idx)%item)
       type is (dropdown_t)
         dd%on_change => on_format_change
      end select
   end if

   ! Bind Digit & Entry Buttons
   call app%bind_button("0", on_0);  call app%bind_button("1", on_1)
   call app%bind_button("2", on_2);  call app%bind_button("3", on_3)
   call app%bind_button("4", on_4);  call app%bind_button("5", on_5)
   call app%bind_button("6", on_6);  call app%bind_button("7", on_7)
   call app%bind_button("8", on_8);  call app%bind_button("9", on_9)
   call app%bind_button(".", on_dot)
   call app%bind_button("EXP", on_exp)
   call app%bind_button("+/-", on_negate)

   ! Bind Operators & Evaluation
   call app%bind_button("+", on_add);  call app%bind_button("-", on_sub)
   call app%bind_button("*", on_mul);  call app%bind_button("/", on_div)
   call app%bind_button("x^y", on_pow); call app%bind_button("MOD", on_mod)
   call app%bind_button("=", on_equals)
   call app%bind_button("(", on_lparen)
   call app%bind_button(")", on_rparen)

   ! Bind Scientific Functions & Constants
   call app%bind_button("sin", on_sin);  call app%bind_button("cos", on_cos)
   call app%bind_button("tan", on_tan);  call app%bind_button("ln", on_ln)
   call app%bind_button("log", on_log);  call app%bind_button("sqrt", on_sqrt)
   call app%bind_button("1/x", on_inv);  call app%bind_button("x!", on_fact)
   call app%bind_button("%", on_pct)
   call app%bind_button("pi", on_pi);    call app%bind_button("e", on_e)
   call app%bind_button("ANS", on_ans)

   ! Bind Memory & Editing Controls
   call app%bind_button("MC", on_mc);    call app%bind_button("MR", on_mr)
   call app%bind_button("M+", on_mplus); call app%bind_button("M-", on_mminus)
   call app%bind_button("CE", on_ce);    call app%bind_button("AC", on_ac)
   call app%bind_button("DEL", on_del)
   call app%bind_button("quit", on_quit)

   app%on_key => on_calc_key
   call log_tape("Ready. Type keys or click keypad.")
   call app%run_loop()

contains

   subroutine focus_btn(id)
      character(len=*), intent(in) :: id
      integer :: bidx
      bidx = app%find_idx(id)
      if (bidx > 0) call app%set_focus(bidx)
   end subroutine focus_btn

   subroutine on_format_change(selected_idx, selected_text)
      integer, intent(in)                      :: selected_idx
      character(kind=ucs4, len=*), intent(in)  :: selected_text
      real(wp) :: cur
      logical  :: ok
      cur = get_display_num(ok)
      if (ok) call set_display_num(cur)
   end subroutine on_format_change

   subroutine on_calc_key(key_code, handled)
      integer, intent(in)  :: key_code
      logical, intent(out) :: handled
      character(len=1)     :: ch

      handled = .false.
      if (key_code == KEY_ENTER) then
         call focus_btn("="); call on_equals(); handled = .true.
      else if (key_code == 127 .or. key_code == 8) then
         call focus_btn("DEL"); call on_del(); handled = .true.
      else if (key_code >= 33 .and. key_code <= 126) then
         ch = achar(key_code)
         select case (ch)
          case ('0':'9'); call focus_btn(ch);    call append_digit(ch); handled = .true.
          case ('.');     call focus_btn(".");   call on_dot();         handled = .true.
          case ('+');     call focus_btn("+");   call on_add();         handled = .true.
          case ('-');     call focus_btn("-");   call on_sub();         handled = .true.
          case ('*','x'); call focus_btn("*");   call on_mul();         handled = .true.
          case ('/');     call focus_btn("/");   call on_div();         handled = .true.
          case ('^');     call focus_btn("x^y"); call on_pow();         handled = .true.
          case ('%');     call focus_btn("%");   call on_pct();         handled = .true.
          case ('!');     call focus_btn("x!");  call on_fact();        handled = .true.
          case ('=');     call focus_btn("=");   call on_equals();      handled = .true.
          case ('e','E'); call focus_btn("EXP"); call on_exp();         handled = .true.
          case ('p','P'); call focus_btn("pi");  call on_pi();          handled = .true.
          case ('s','S'); call focus_btn("sin"); call on_sin();         handled = .true.
          case ('o','O'); call focus_btn("cos"); call on_cos();         handled = .true.
          case ('t','T'); call focus_btn("tan"); call on_tan();         handled = .true.
          case ('l','L'); call focus_btn("ln");  call on_ln();          handled = .true.
          case ('r','R'); call focus_btn("sqrt");call on_sqrt();        handled = .true.
          case ('c','C'); call focus_btn("AC");  call on_ac();          handled = .true.
          case ('q','Q'); call focus_btn("quit");call on_quit();        handled = .true.
          case ('(');     call focus_btn("(");   call on_lparen();      handled = .true.
          case (')');     call focus_btn(")");   call on_rparen();      handled = .true.
         end select
      end if
   end subroutine on_calc_key

   function get_display_num(ok) result(val)
      logical, intent(out)          :: ok
      real(wp)                      :: val
      character(len=:), allocatable :: s
      integer(int64)                :: ival
      integer                       :: ios

      s = trim(adjustl(app%get_value("display")))
      if (len(s) > 2 .and. (s(1:2) == "0x" .or. s(1:2) == "0X")) then
         read(s(3:), '(z64)', iostat=ios) ival
         ok = (ios == 0)
         val = merge(real(ival, wp), 0.0_wp, ok)
      else if (len(s) > 2 .and. (s(1:2) == "0b" .or. s(1:2) == "0B")) then
         read(s(3:), '(b64)', iostat=ios) ival
         ok = (ios == 0)
         val = merge(real(ival, wp), 0.0_wp, ok)
      else
         call eval_expr(s, val, ok)
      end if
   end function get_display_num

   subroutine on_equals()
      real(wp)                      :: rhs, res
      logical                       :: ok
      character(len=:), allocatable :: expr_txt
      character(len=128)            :: entry

      expr_txt = trim(adjustl(app%get_value("display")))
      rhs = get_display_num(ok)
      if (.not. ok) then
         call app%set_value("display", "Error")
         pending_op = ""
         clear_next = .true.
         return
      end if

      if (len_trim(pending_op) == 0) then
         accumulator = rhs
         call set_display_num(rhs)
         if (scan(expr_txt, "+-*/^()") > 0) then
            write(entry, '(a, " = ", g0.10)') expr_txt, rhs
            call log_tape(trim(entry))
         end if
         clear_next = .true.
         return
      end if

      select case (trim(pending_op))
       case ("+"); res = accumulator + rhs
       case ("-"); res = accumulator - rhs
       case ("*"); res = accumulator * rhs
       case ("/")
         if (abs(rhs) < tiny(1.0_wp)) then
            call app%set_value("display", "Error")
            pending_op = ""
            clear_next = .true.
            return
         end if
         res = accumulator / rhs
       case ("^"); res = accumulator ** rhs
       case ("MOD"); res = modulo(accumulator, rhs)
       case default; res = rhs
      end select

      write(entry, '(g0.8, " ", a, " ", a, " = ", g0.10)') &
         accumulator, trim(pending_op), expr_txt, res
      call log_tape(trim(entry))
      accumulator = res
      call set_display_num(res)
      pending_op = ""
      clear_next = .true.
   end subroutine on_equals

   ! --- Recursive-Descent Arithmetic Parser (+, -, *, /, ^, parentheses) ---
   subroutine eval_expr(str, val, ok)
      character(len=*), intent(in) :: str
      real(wp), intent(out)        :: val
      logical, intent(out)         :: ok
      integer                      :: pos
      pos = 1
      ok  = .true.
      val = parse_add_sub(str, pos, ok)
      call skip_ws(str, pos)
      if (pos <= len(str)) ok = .false.
      if (.not. ok) val = 0.0_wp
   end subroutine eval_expr
   subroutine skip_ws(s, p)
      character(len=*), intent(in) :: s
      integer, intent(inout)       :: p
      do while (p <= len(s))
         if (s(p:p) /= ' ') exit
         p = p + 1
      end do
   end subroutine skip_ws


   recursive function parse_add_sub(s, p, ok) result(v)
      character(len=*), intent(in) :: s
      integer, intent(inout)       :: p
      logical, intent(inout)       :: ok
      real(wp)                     :: v, rhs
      character(len=1)             :: op
      v = parse_mul_div(s, p, ok)
      do while (ok)
         call skip_ws(s, p)
         if (p > len(s)) exit
         op = s(p:p)
         if (op /= '+' .and. op /= '-') exit
         p = p + 1
         rhs = parse_mul_div(s, p, ok)
         if (op == '+') v = v + rhs
         if (op == '-') v = v - rhs
      end do
   end function parse_add_sub

   recursive function parse_mul_div(s, p, ok) result(v)
      character(len=*), intent(in) :: s
      integer, intent(inout)       :: p
      logical, intent(inout)       :: ok
      real(wp)                     :: v, rhs
      character(len=1)             :: op
      v = parse_pow(s, p, ok)
      do while (ok)
         call skip_ws(s, p)
         if (p > len(s)) exit
         op = s(p:p)
         if (op /= '*' .and. op /= '/') exit
         p = p + 1
         rhs = parse_pow(s, p, ok)
         if (op == '*') then
            v = v * rhs
         else
            if (abs(rhs) < tiny(1.0_wp)) then
               ok = .false.; return
            end if
            v = v / rhs
         end if
      end do
   end function parse_mul_div

   recursive function parse_pow(s, p, ok) result(v)
      character(len=*), intent(in) :: s
      integer, intent(inout)       :: p
      logical, intent(inout)       :: ok
      real(wp)                     :: v, rhs
      v = parse_unary(s, p, ok)
      call skip_ws(s, p)
      if (ok .and. p <= len(s)) then
         if (s(p:p) == '^') then
            p = p + 1
            rhs = parse_pow(s, p, ok)
            v = v ** rhs
         end if
      end if
   end function parse_pow

   recursive function parse_unary(s, p, ok) result(v)
      character(len=*), intent(in) :: s
      integer, intent(inout)       :: p
      logical, intent(inout)       :: ok
      real(wp)                     :: v
      call skip_ws(s, p)
      if (p <= len(s)) then
         if (s(p:p) == '+') then
            p = p + 1
            v = parse_unary(s, p, ok)
            return
         else if (s(p:p) == '-') then
            p = p + 1
            v = -parse_unary(s, p, ok)
            return
         end if
      end if
      v = parse_atom(s, p, ok)
   end function parse_unary

   recursive function parse_atom(s, p, ok) result(v)
      character(len=*), intent(in) :: s
      integer, intent(inout)       :: p
      logical, intent(inout)       :: ok
      real(wp)                     :: v
      integer                      :: start_p, ios
      call skip_ws(s, p)
      if (p > len(s)) then
         ok = .false.; v = 0.0_wp; return
      end if
      if (s(p:p) == '(') then
         p = p + 1
         v = parse_add_sub(s, p, ok)
         call skip_ws(s, p)
         if (p <= len(s)) then
            if (s(p:p) == ')') then
               p = p + 1
            else
               ok = .false.
            end if
         else
            ok = .false.
         end if
      else
         start_p = p
         do while (p <= len(s))
            if (index('0123456789.', s(p:p)) > 0) then
               p = p + 1
            else if ((s(p:p) == 'e' .or. s(p:p) == 'E') .and. p > start_p) then
               p = p + 1
               if (p <= len(s)) then
                  if (s(p:p) == '+' .or. s(p:p) == '-') p = p + 1
               end if
            else
               exit
            end if
         end do
         if (p == start_p) then
            ok = .false.; v = 0.0_wp; return
         end if
         read(s(start_p:p-1), *, iostat=ios) v
         if (ios /= 0) ok = .false.
      end if
   end function parse_atom

   subroutine append_digit(ch)
      character(len=*), intent(in) :: ch
      character(len=:), allocatable :: cur
      cur = trim(adjustl(app%get_value("display")))
      if (clear_next .or. cur == "0" .or. cur == "Error") then
         if (ch == ".") then
            call app%set_value("display", "0.")
         else
            call app%set_value("display", ch)
         end if
         clear_next = .false.
      else
         if (ch == "." .and. index(cur, ".") > 0) return
         call app%set_value("display", cur // ch)
      end if
   end subroutine append_digit

   subroutine set_display_num(val)
      real(wp), intent(in) :: val
      character(len=64) :: buf
      character(len=:), allocatable :: fmt_mode
      integer(int64) :: ival

      fmt_mode = trim(app%get_selected_text("format"))
      select case (fmt_mode)
       case ("Sci")
         write(buf, '(es16.8)') val
       case ("Hex")
         ival = nint(val, kind=int64)
         write(buf, '("0x", z0)') ival
       case ("Bin")
         ival = nint(val, kind=int64)
         write(buf, '("0b", b0)') ival
       case default
         if (abs(val - anint(val)) < 1.0e-12_wp .and. abs(val) < 1.0e14_wp) then
            write(buf, '(i0)') nint(val, kind=int64)
         else
            write(buf, '(g0.12)') val
         end if
      end select
      call app%set_value("display", trim(adjustl(buf)))
   end subroutine set_display_num

   subroutine log_tape(msg)
      character(len=*), intent(in) :: msg
      if (app%get_checked("tape log")) then
         call app%log_append("tape", msg)
      end if
   end subroutine log_tape

   subroutine queue_binary_op(op)
      character(len=*), intent(in) :: op
      logical :: ok
      real(wp) :: cur
      if (len_trim(pending_op) > 0 .and. .not. clear_next) then
         call on_equals()
      end if
      cur = get_display_num(ok)
      if (ok) then
         accumulator = cur
         pending_op = op
         clear_next = .true.
      end if
   end subroutine queue_binary_op

   subroutine apply_unary(op_name)
      character(len=*), intent(in) :: op_name
      real(wp) :: x, res, factor
      logical :: ok, is_deg, is_inv
      character(len=128) :: entry
      real(wp), parameter :: pi = acos(-1.0_wp)

      x = get_display_num(ok)
      if (.not. ok) then
         call app%set_value("display", "Error")
         return
      end if

      is_deg = (app%get_selected_text("deg") == "DEG")
      is_inv = app%get_checked("inverse (2nd)")
      factor = merge(pi / 180.0_wp, 1.0_wp, is_deg)

      select case (op_name)
       case ("sin")
         if (is_inv) then
            if (abs(x) > 1.0_wp) goto 900
            res = asin(x) / factor
         else
            res = sin(x * factor)
         end if
       case ("cos")
         if (is_inv) then
            if (abs(x) > 1.0_wp) goto 900
            res = acos(x) / factor
         else
            res = cos(x * factor)
         end if
       case ("tan")
         if (is_inv) then
            res = atan(x) / factor
         else
            res = tan(x * factor)
         end if
       case ("ln")
         if (is_inv) then
            res = exp(x)
         else
            if (x <= 0.0_wp) goto 900
            res = log(x)
         end if
       case ("log")
         if (is_inv) then
            res = 10.0_wp ** x
         else
            if (x <= 0.0_wp) goto 900
            res = log10(x)
         end if
       case ("sqrt")
         if (is_inv) then
            res = x * x
         else
            if (x < 0.0_wp) goto 900
            res = sqrt(x)
         end if
       case ("inv")
         if (abs(x) < tiny(1.0_wp)) goto 900
         res = 1.0_wp / x
       case ("fact")
         if (x < 0.0_wp .or. x > 170.0_wp) goto 900
         res = gamma(x + 1.0_wp)
       case ("pct")
         res = x / 100.0_wp
       case default
         res = x
      end select

      call set_display_num(res)
      write(entry, '(a, "(", g0.8, ") = ", g0.10)') trim(op_name), x, res
      call log_tape(trim(entry))
      clear_next = .true.
      return

900   call app%set_value("display", "Error")
      clear_next = .true.
   end subroutine apply_unary

   ! --- Button Callbacks ---

   subroutine on_0(); call append_digit("0"); end subroutine
   subroutine on_1(); call append_digit("1"); end subroutine
   subroutine on_2(); call append_digit("2"); end subroutine
   subroutine on_3(); call append_digit("3"); end subroutine
   subroutine on_4(); call append_digit("4"); end subroutine
   subroutine on_5(); call append_digit("5"); end subroutine
   subroutine on_6(); call append_digit("6"); end subroutine
   subroutine on_7(); call append_digit("7"); end subroutine
   subroutine on_8(); call append_digit("8"); end subroutine
   subroutine on_9(); call append_digit("9"); end subroutine
   subroutine on_dot(); call append_digit("."); end subroutine
   subroutine on_exp(); call append_digit("e"); end subroutine
   subroutine on_lparen(); call append_digit("("); end subroutine
   subroutine on_rparen(); call append_digit(")"); end subroutine
   subroutine on_negate()
      real(wp) :: x
      logical :: ok
      x = get_display_num(ok)
      if (ok) call set_display_num(-x)
   end subroutine on_negate
   subroutine on_add(); call queue_binary_op("+"); end subroutine
   subroutine on_sub(); call queue_binary_op("-"); end subroutine
   subroutine on_mul(); call queue_binary_op("*"); end subroutine
   subroutine on_div(); call queue_binary_op("/"); end subroutine
   subroutine on_pow(); call queue_binary_op("^"); end subroutine
   subroutine on_mod(); call queue_binary_op("MOD"); end subroutine
   subroutine on_sin(); call apply_unary("sin"); end subroutine
   subroutine on_cos(); call apply_unary("cos"); end subroutine
   subroutine on_tan(); call apply_unary("tan"); end subroutine
   subroutine on_ln(); call apply_unary("ln"); end subroutine
   subroutine on_log(); call apply_unary("log"); end subroutine
   subroutine on_sqrt(); call apply_unary("sqrt"); end subroutine
   subroutine on_inv(); call apply_unary("inv"); end subroutine
   subroutine on_fact(); call apply_unary("fact"); end subroutine
   subroutine on_pct(); call apply_unary("pct"); end subroutine
   subroutine on_pi()
      call set_display_num(acos(-1.0_wp))
      clear_next = .true.
   end subroutine on_pi
   subroutine on_e()
      call set_display_num(exp(1.0_wp))
      clear_next = .true.
   end subroutine on_e
   subroutine on_ans()
      call set_display_num(accumulator)
      clear_next = .true.
   end subroutine on_ans
   subroutine on_mc()
      memory_val = 0.0_wp
      call log_tape("Memory cleared")
   end subroutine on_mc
   subroutine on_mr()
      call set_display_num(memory_val)
      clear_next = .true.
   end subroutine on_mr
   subroutine on_mplus()
      logical :: ok
      real(wp) :: v
      v = get_display_num(ok)
      if (ok) then
         memory_val = memory_val + v
         call log_tape("M+ updated")
         clear_next = .true.
      end if
   end subroutine on_mplus
   subroutine on_mminus()
      logical :: ok
      real(wp) :: v
      v = get_display_num(ok)
      if (ok) then
         memory_val = memory_val - v
         call log_tape("M- updated")
         clear_next = .true.
      end if
   end subroutine on_mminus
   subroutine on_ce()
      call app%set_value("display", "0")
      clear_next = .true.
   end subroutine on_ce
   subroutine on_ac()
      accumulator = 0.0_wp
      pending_op = ""
      clear_next = .true.
      call app%set_value("display", "0")
      call log_tape("--- Cleared ---")
   end subroutine on_ac
   subroutine on_del()
      character(len=:), allocatable :: cur
      integer :: n
      cur = trim(adjustl(app%get_value("display")))
      n = len(cur)
      if (n <= 1 .or. cur == "Error") then
         call app%set_value("display", "0")
         clear_next = .true.
      else
         call app%set_value("display", cur(1:n-1))
      end if
   end subroutine on_del
   subroutine on_quit()
      call app%quit()
   end subroutine on_quit
end program scalc
