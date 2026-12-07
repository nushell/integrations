#!/usr/bin/env nu
# Author: hustcer
# Created: 2025/03/10 08:25:20
# Description: Script to run before removing Nushell.

# Remove /usr/bin/nu from /etc/shells
def 'remove-nu-from-shells' [
  shells_file: path = '/etc/shells'
] {
  if not ($shells_file | path exists) {
    return
  }
  let kept = open --raw $shells_file
    | lines
    | where ($it | str trim) != '/usr/bin/nu'
  # Keep a trailing newline when non-empty to prevent other packages from
  # appending onto the last line.
  let new_content = if ($kept | is-empty) {
    ""
  } else {
    ($kept | str join "\n") ++ "\n"
  }
  $new_content | save -rf $shells_file
}

def main [] {
  remove-nu-from-shells
}
