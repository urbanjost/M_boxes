program demo1
    use tui_oop
    implicit none

    type(screen_t)      :: app
    type(textbox_t)     :: help_box
    type(inputbox_t)    :: mesh_input, iter_input
    type(progressbar_t) :: cpu_bar

    call help_box%init(row=2, col=4, width=46, height=3, title="Controls", &
                       text="Type to edit | TAB: Switch | ESC: Quit", fg_color=COLOR_GREEN)

    call mesh_input%init(row=6, col=4, width=46, title="Mesh File", initial_val="airfoil_v2.msh")
    call iter_input%init(row=10, col=4, width=46, title="Max Iterations", initial_val="5000")

    call cpu_bar%init(row=14, col=4, width=46, title="Cluster Load", initial_val=0.60)

    call app%add_widget(help_box)
    call app%add_widget(mesh_input)
    call app%add_widget(iter_input)
    call app%add_widget(cpu_bar)

    call app%run_loop()

end program demo1
