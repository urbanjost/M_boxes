#!/bin/bash
(
cat README.md
for NAME in tui_calc tui_choose tui_confirm tui_date tui_file tui_kb tui_log getargs bashc
do
( 
$NAME --help
)
done) |tui_log
for NAME in tui_calc tui_choose tui_confirm tui_date tui_file tui_kb tui_log # getargs bashc
do
   $NAME
done
