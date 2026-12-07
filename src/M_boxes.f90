module M_boxes
  implicit none
  private

  public :: say_hello
contains
  subroutine say_hello
    print *, "Hello, M_boxes!"
  end subroutine say_hello
end module M_boxes
