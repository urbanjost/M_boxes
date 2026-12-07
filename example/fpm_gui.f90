program fpm_gui
! ### Example Program: Interactive `fpm` Runner (`example/fpm_gui.f90`)
!
! This example uses `screen%load_form` to construct an interactive
!`fpm` control panel in 10 lines of layout template, binds the `Build`,
!`Test`, `Run`, and `Quit` buttons to callbacks, executes `fpm` via
!`execute_command_line`, and streams the output into the scrollable
!`textlog_t` pane.

    use, intrinsic :: iso_fortran_env, only: output_unit
    use tui_oop
    implicit none

    type(screen_t), target :: app
    type(textlog_t) :: output_log

    character(len=50), parameter :: form_blueprint(9) = [ &
        "# fpm Interactive Workbench (Mouse + Keys)        ", &
        "Profile: [_________________________]              ", &
        "Target:  [_________________________]              ", &
        "[x] Verbose Output (--verbose)                    ", &
        "[ ] Release Optimization (--profile release)      ", &
        "                                                  ", &
        "< Build >  < Test >  < Run >  < Capture >         ", &
        "< Quit >                                          ", &
        "                                                  "  &
    ]

    call app%load_form(form_blueprint, start_row=2, start_col=3)

    ! Bind callbacks to the declarative buttons by ID
    call app%bind_button("build", on_build)
    call app%bind_button("test",  on_test)
    call app%bind_button("run",   on_run)
    call app%bind_button("quit",  on_quit)
    call app%bind_button("capture", on_capture)

    ! Add a scrollable command output pane on the right
    call output_log%init(row=4, col=52, width=49, height=18, title="fpm Output (Mouse Wheel / ↑↓)")
    call output_log%append("Ready. Click a button or press TAB + ENTER.")
    call app%add_widget(output_log)

    app%on_resize => handle_resize
    call app%run_loop()

contains

    subroutine run_fpm_subcommand(subcmd)
        character(len=*), intent(in) :: subcmd
        character(kind=ucs4, len=:), allocatable :: prof_u, targ_u
        character(len=256) :: cmd, line_buf
        integer :: unit_num, ios, exit_stat

        prof_u = trim(app%get_value("profile"))
        targ_u = trim(app%get_value("target"))

        cmd = "fpm " // trim(subcmd)
        if (app%get_checked("release optimization (--profile release)")) then
            cmd = trim(cmd) // " --profile release"
        else if (len(prof_u) > 0) then
            cmd = trim(cmd) // " --profile " // ucs4_to_utf8(prof_u)
        end if

        if (len(targ_u) > 0) then
            cmd = trim(cmd) // " --target " // ucs4_to_utf8(targ_u)
        end if

        if (app%get_checked("verbose output (--verbose)")) then
            cmd = trim(cmd) // " --verbose"
        end if

        call log_msg("$ " // trim(cmd))
        call execute_command_line(trim(cmd) // " > .fpm_tui_out.tmp 2>&1", exitstat=exit_stat)

        open(newunit=unit_num, file=".fpm_tui_out.tmp", status="old", action="read", iostat=ios)
        if (ios == 0) then
            do
                read(unit_num, '(A)', iostat=ios) line_buf
                if (ios /= 0) exit
                call log_msg(trim(line_buf))
            end do
            close(unit_num, status="delete")
        end if
    end subroutine run_fpm_subcommand

    subroutine on_build()
        call run_fpm_subcommand("build")
    end subroutine on_build

    subroutine on_test()
        call run_fpm_subcommand("test")
    end subroutine on_test

    subroutine on_run()
        call run_fpm_subcommand("run")
    end subroutine on_run

    subroutine on_quit()
        call app%quit()
    end subroutine on_quit

    subroutine log_msg(msg)
        character(len=*), intent(in) :: msg
        integer :: n
        n = size(app%widgets)
        select type (lg => app%widgets(n)%item)
        type is (textlog_t)
            call lg%append(utf8_to_ucs4(msg))
        end select
    end subroutine log_msg

subroutine handle_resize(rows, cols)
    integer, intent(in) :: rows, cols
    integer :: n
    n = size(app%widgets)
    app%widgets(n)%item%col    = 52
    app%widgets(n)%item%width  = max(24, cols - 53)
    app%widgets(n)%item%height = max(8, rows - 5)
end subroutine handle_resize

    subroutine on_capture()
        call app%dump_ansi("fpm_screen.ansi")
        call log_msg("[SHOT] Saved ANSI screen to fpm_screen.ansi")
    end subroutine on_capture

end program fpm_gui
