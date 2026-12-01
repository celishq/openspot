#!/bin/sh
for file in 'Documents/Report.pages' 'Documents/Work/Report 2026.key' 'Desktop/report-draft.txt' 'Documents/Taxes/Report Q3.numbers' 'Downloads/report-summary.rtf' 'Documents/Work/Report notes.md'; do
  printf 'item=/Users/you/%s\ntitle=%s\ndetail=Opened 2 h ago · ~/%s\nicon=/Users/you/%s\n\n' "$file" "${file##*/}" "${file%/*}" "$file"
done
