#!/usr/bin/env nu
# Run with: nu --no-config-file tests/package-shells.nu
# Unit tests for /etc/shells handling in post-install.nu and pre-remove.nu.

use std/assert

def test-add-shells [tmp: path] {
  source ../scripts/post-install.nu

  # 1. Appends to a standard /etc/shells with trailing newline
  let standard = ($tmp | path join 'add-standard')
  "/bin/sh\n/bin/bash\n" | save -f $standard
  add-shells $standard
  assert equal (open --raw $standard) "/bin/sh\n/bin/bash\n/usr/bin/nu\n"

  # 2. Handles missing trailing newline without merging onto the last line
  let no_nl = ($tmp | path join 'add-no-nl')
  "/bin/sh" | save -f $no_nl
  add-shells $no_nl
  assert equal (open --raw $no_nl) "/bin/sh\n/usr/bin/nu\n"

  # 3. Handles an empty file without inserting a leading blank line
  let empty = ($tmp | path join 'add-empty')
  "" | save -f $empty
  add-shells $empty
  assert equal (open --raw $empty) "/usr/bin/nu\n"

  # 4. Idempotent when /usr/bin/nu is already present (exact or with whitespace)
  let existing = ($tmp | path join 'add-existing')
  "/bin/sh\n/usr/bin/nu\n" | save -f $existing
  add-shells $existing
  assert equal (open --raw $existing) "/bin/sh\n/usr/bin/nu\n"

  let padded = ($tmp | path join 'add-padded')
  "/bin/sh\n  /usr/bin/nu  \n" | save -f $padded
  add-shells $padded
  assert equal (open --raw $padded) "/bin/sh\n  /usr/bin/nu  \n"

  # 5. Does not falsely skip on commented or prefix-matching entries
  let similar = ($tmp | path join 'add-similar')
  "# /usr/bin/nu\n/usr/bin/nushell\n/usr/bin/nu-nightly\n" | save -f $similar
  add-shells $similar
  assert equal (open --raw $similar) "# /usr/bin/nu\n/usr/bin/nushell\n/usr/bin/nu-nightly\n/usr/bin/nu\n"

  # 6. No-op when /etc/shells does not exist
  let missing = ($tmp | path join 'add-missing')
  add-shells $missing
  assert not ($missing | path exists)
}

def test-remove-shells [tmp: path] {
  source ../scripts/pre-remove.nu

  # 1. Removes only exact /usr/bin/nu entries while keeping comments and similar paths
  let mixed = ($tmp | path join 'rm-mixed')
  "# /usr/bin/nu\n/bin/sh\n/usr/bin/nu\n/usr/bin/nushell\n/usr/bin/nu-nightly\n" | save -f $mixed
  remove-nu-from-shells $mixed
  assert equal (open --raw $mixed) "# /usr/bin/nu\n/bin/sh\n/usr/bin/nushell\n/usr/bin/nu-nightly\n"

  # 2. Removes entry with surrounding whitespace
  let padded = ($tmp | path join 'rm-padded')
  "/bin/sh\n  /usr/bin/nu \n/bin/zsh\n" | save -f $padded
  remove-nu-from-shells $padded
  assert equal (open --raw $padded) "/bin/sh\n/bin/zsh\n"

  # 3. Leaves empty file (no stray blank line) when /usr/bin/nu was the only entry
  let only_nu = ($tmp | path join 'rm-only')
  "/usr/bin/nu\n" | save -f $only_nu
  remove-nu-from-shells $only_nu
  assert equal (open --raw $only_nu) ""

  # 4. No-op when absent or when /etc/shells does not exist
  let absent = ($tmp | path join 'rm-absent')
  "/bin/sh\n" | save -f $absent
  remove-nu-from-shells $absent
  assert equal (open --raw $absent) "/bin/sh\n"

  let missing = ($tmp | path join 'rm-missing')
  remove-nu-from-shells $missing
  assert not ($missing | path exists)
}

def main [] {
  let tmp = (mktemp --directory)
  try {
    test-add-shells $tmp
    test-remove-shells $tmp
    print 'Passed 12 /etc/shells script unit checks'
  } finally {
    rm -rf $tmp
  }
}
