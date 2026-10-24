#!/usr/bin/env nu

# Terminal width: explicit override, else the real terminal, else a sane default.
def dashboard-width [] {
  let override = ($env.DASHBOARD_WIDTH? | default "")
  if ($override != "") {
    ($override | into int)
  } else {
    (try { (term size | get columns) } catch { 100 })
  }
}

# One table row per record. If a record's fields fit on one line, they print on
# one line with every field right-padded to its column width (columns stay
# aligned); only records that do not fit are stacked one field per line. The
# `thin` theme draws the separator between records, header_on_separator folds the
# section title into the top border (so no header line is spent), and naming the
# column makes the frame span the full terminal width.
def show-rows [rows, cols, width, title] {
  if ($rows | is-empty) { return "" }

  let inner = ($width - 4)
  let n = ($cols | length)
  let maxes = ($cols | each {|c|
    ($rows | each {|r| (($r | get -o $c | default "" | into string) | str length) } | math max)
  })
  let cells = ($rows | each {|r|
    let vals = ($cols | each {|c| $r | get -o $c | default "" | into string })
    let parts = ($vals | enumerate | each {|e|
      if $e.index < ($n - 1) {
        $e.item | fill --alignment right --character " " --width ($maxes | get $e.index)
      } else {
        $e.item
      }
    })
    let line = ($parts | str join "  ")
    if (($line | str length) <= $inner) { $line } else { $vals | str join (char nl) }
  })
  $cells | wrap $title | table --index false --width $width --theme thin
}

def main [] {
  $env.config.table.header_on_separator = true

  let width = (dashboard-width)
  let events_tsv = (^events --tsv | complete | get stdout)
  let inbox_tsv = (^inbox --tsv | complete | get stdout)

  print (^date '+%A, %B %d, %Y')
  print ""

  print (show-rows ($events_tsv | from tsv | select date summary) [date summary] $width "Events")
  print ""

  print (show-rows ($inbox_tsv | from tsv | select date from subject) [date from subject] $width "Inbox")
}
