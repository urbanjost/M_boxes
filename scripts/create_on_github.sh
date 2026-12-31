#!/bin/bash

################################################################################
SKIP(){
gh repo delete M_boxes 
}
gh repo create M_boxes --public --source=. --push

################################################################################
# push an existing repository from the command line

git remote add origin https://github.com/urbanjost/M_boxes.git
git branch -M main
git push -u origin main
################################################################################
gh repo edit --add-topic "fortran-package-manager"
gh repo edit --add-topic "TUI"
gh repo edit --add-topic "OOP"
gh repo edit --add-topic "fortran"
gh repo edit --description "A Fortran module for building TUI"
################################################################################
