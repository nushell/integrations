#!/usr/bin/env nu
# Run with: nu --no-config-file tests/package-hooks.nu --image ubuntu:24.04
# Only disposable container files are writable; source scripts are read-only.
# cspell:words esac mktemp roothome

const SCRIPTS_DIR = path self ../scripts

def run-container [
  image: string
  expanded_scripts: path
  runner_mount: string
  code: string
  args: list<string>
  label: string
] {
  let result = (
    ^docker run --rm --network none --user 0
      --volume $'($expanded_scripts):/scripts:ro'
      --volume $runner_mount
      $image /bin/sh -c $code ...$args
    | complete
  )
  if $result.exit_code != 0 {
    error make {msg: $'($label): ($result.stderr | str trim)'}
  }
}

def main [--image: string = 'ubuntu:24.04', --scripts-dir: path = $SCRIPTS_DIR] {
  let expanded_scripts = ($scripts_dir | path expand)
  let runner_mount = $'($expanded_scripts | path join run-nu-hook.sh):/usr/libexec/nushell/run-nu-hook.sh:ro'

  let fixture_code = r##'
set -eu
scenario="$1"
hook="$2"
fixture=$(mktemp -d)
mkdir "$fixture/bin"
printf '#!/bin/sh\nprintf "%%s\\n" "$HOME" "$XDG_CONFIG_HOME" "$1" > "$XDG_CONFIG_HOME/invocation"\n' > "$fixture/bin/nu"
chmod +x "$fixture/bin/nu"
export PATH="$fixture/bin:/usr/bin:/bin"
export HOME=/root
unset XDG_CONFIG_HOME
mv /root "$fixture/original-root"
expected_failure=false
repair=false
case "$scenario" in
  normal) mkdir /root; chmod 750 /root ;;
  atomic-absolute|atomic-explicit-default) ln -s /var/roothome /root; repair=true ;;
  atomic-relative) ln -s var/roothome /root; repair=true ;;
  atomic-xdg|atomic-new-xdg) ln -s /var/roothome /root ;;
  custom-home|custom-home-xdg) export HOME="$fixture/home"; ln -s "$fixture/custom-target" "$HOME" ;;
  readonly-home-xdg) export HOME="$fixture/home"; ln -s /proc/nushell-missing-home "$HOME" ;;
  other-root|other-root-xdg) ln -s "$fixture/custom-target" /root ;;
  chained-root) ln -s "$fixture/next" /root; ln -s /var/roothome "$fixture/next" ;;
  linked-target|linked-target-xdg) ln -s /var/roothome /root; ln -s "$fixture/custom-target" /var/roothome ;;
  cycle-xdg) ln -s root /root ;;
  linked-var) mv /var "$fixture/original-var"; ln -s "$fixture/original-var" /var; ln -s /var/roothome /root ;;
  empty-env) export HOME=; export XDG_CONFIG_HOME=; cd "$fixture" ;;
  unset-env) unset HOME; cd "$fixture" ;;
esac
case "$scenario" in
  atomic-explicit-default) export XDG_CONFIG_HOME=/root/.config ;;
  *-xdg) export XDG_CONFIG_HOME="$fixture/config"; mkdir "$XDG_CONFIG_HOME" ;;
esac
case "$scenario" in
  atomic-new-xdg) export XDG_CONFIG_HOME="$fixture/new-config" ;;
  custom-home|other-root|chained-root|linked-target|linked-var) expected_failure=true ;;
esac
if /bin/sh "/scripts/$hook.sh" > "$fixture/stdout" 2> "$fixture/stderr"; then
  status=0
else
  status=$?
fi
if "$expected_failure"; then
  [ "$status" -ne 0 ]
else
  if [ "$status" -ne 0 ]; then cat "$fixture/stderr" >&2; exit 1; fi
  case "$scenario" in
    empty-env|unset-env) expected_home="$fixture" ;;
    *) expected_home="$HOME" ;;
  esac
  expected_config="${XDG_CONFIG_HOME:-$expected_home/.config}"
  printf '%s\n' "$expected_home" "$expected_config" "/usr/libexec/nushell/$hook.nu" > "$fixture/expected"
  cmp "$fixture/expected" "$expected_config/invocation"
fi
if "$repair"; then
  [ -L /root ]
  [ "$(stat -c %a /var/roothome)" = 700 ]
else
  [ ! -e /var/roothome ]
  [ ! -e "$fixture/custom-target" ]
fi
if [ "$scenario" = normal ]; then [ "$(stat -c %a /root)" = 750 ]; fi
if [ "$scenario" = linked-target ] || [ "$scenario" = linked-target-xdg ]; then
  [ -L /var/roothome ]
fi
'##
  # Maintainer script action handling and Debian shells.d integration.
  # /usr/sbin/update-shells is stubbed so the shells.d path is also exercised on images
  # that don't ship debianutils with it; the fragment lives in the disposable container.
  let action_code = r##'
set -eu
script="$1"; target="$2"; action="$3"; shells_d="$4"; expected="$5"
fixture=$(mktemp -d)
mkdir "$fixture/bin"
printf '#!/bin/sh\nprintf "%%s\\n" "$@" > "%s/args"\n' "$fixture" > "$fixture/bin/nu"
chmod +x "$fixture/bin/nu"
export PATH="$fixture/bin:/usr/bin:/bin"
export HOME="$fixture/home" XDG_CONFIG_HOME="$fixture/config"
mkdir "$HOME"
if [ "$shells_d" = true ]; then
  [ -x /usr/sbin/update-shells ] || { printf '#!/bin/sh\n' > /usr/sbin/update-shells; chmod +x /usr/sbin/update-shells; }
  mkdir -p /usr/share/debianutils/shells.d
  echo /usr/bin/nu > /usr/share/debianutils/shells.d/nushell
else
  rm -f /usr/share/debianutils/shells.d/nushell
fi
if [ -n "$action" ]; then /bin/sh "/scripts/$script.sh" "$action"; else /bin/sh "/scripts/$script.sh"; fi
case "$expected" in
  skip) [ ! -e "$fixture/args" ] ;;
  run) [ "$(cat "$fixture/args")" = "/usr/libexec/nushell/$target.nu" ] ;;
  skip-shells) printf '%s\n' "/usr/libexec/nushell/$target.nu" --skip-shells | cmp - "$fixture/args" ;;
  *) echo "unknown expected mode: $expected" >&2; exit 1 ;;
esac
'##
  # Verify nFPM's Arch Linux `.INSTALL` function wrapping: sourcing post_install and
  # pre_remove functions must run nu and return cleanly without exiting, enabling `set -e`,
  # or mutating caller environment variables.
  let arch_wrap_code = r##'
set -u
fixture=$(mktemp -d) || exit 1
mkdir "$fixture/bin" || exit 1
printf '#!/bin/sh\nprintf "%%s\\n" "$@" >> "%s/calls"\n' "$fixture" > "$fixture/bin/nu"
chmod +x "$fixture/bin/nu" || exit 1
export PATH="$fixture/bin:/usr/bin:/bin"
export HOME="$fixture/home" XDG_CONFIG_HOME="$fixture/config"
mkdir "$HOME" || exit 1
{
  printf 'post_install() {\n'
  cat /scripts/post-install.sh
  printf '\n}\npre_remove() {\n'
  cat /scripts/pre-remove.sh
  printf '\n}\n'
} > "$fixture/install.sh"
# shellcheck disable=SC1090
. "$fixture/install.sh"
post_install 0.117.0-1 || exit 1
pre_remove 0.117.0-1 || exit 1
case "$-" in
  *e*) echo "hook leaked set -e into caller shell" >&2; exit 1 ;;
esac
printf 'after\n' >> "$fixture/calls"
printf '%s\n' \
  /usr/libexec/nushell/post-install.nu \
  /usr/libexec/nushell/pre-remove.nu \
  after | cmp - "$fixture/calls"
'##
  let scenarios = [
    normal atomic-absolute atomic-relative atomic-explicit-default
    atomic-xdg atomic-new-xdg custom-home custom-home-xdg readonly-home-xdg
    other-root other-root-xdg chained-root linked-target linked-target-xdg
    cycle-xdg linked-var empty-env unset-env
  ]
  for scenario in $scenarios {
    for hook in [post-install pre-remove] {
      run-container $image $expanded_scripts $runner_mount $fixture_code [fixture $scenario $hook] $'($scenario) / ($hook)'
    }
  }
  let action_cases = [
    [script            target        action             shells_d expected];
    # Debian/Ubuntu prerm
    [deb-pre-remove    pre-remove    remove             false    run]
    [deb-pre-remove    pre-remove    remove             true     skip]
    [deb-pre-remove    pre-remove    upgrade            false    skip]
    [deb-pre-remove    pre-remove    failed-upgrade     false    skip]
    [deb-pre-remove    pre-remove    deconfigure        false    skip]
    [deb-pre-remove    pre-remove    ''                 false    skip]
    # Debian/Ubuntu postinst
    [deb-post-install  post-install  configure          false    run]
    [deb-post-install  post-install  configure          true     skip-shells]
    [deb-post-install  post-install  abort-upgrade      false    skip]
    [deb-post-install  post-install  abort-remove       false    skip]
    [deb-post-install  post-install  abort-deconfigure  false    skip]
    [deb-post-install  post-install  ''                 false    skip]
    # RPM %preun
    [rpm-pre-remove    pre-remove    '0'                false    run]
    [rpm-pre-remove    pre-remove    '1'                false    skip]
    [rpm-pre-remove    pre-remove    '2'                false    skip]
    [rpm-pre-remove    pre-remove    ''                 false    skip]
    # Alpine (.pre-deinstall) & Arch Linux (pre_remove): $1 is package version
    [pre-remove        pre-remove    ''                 false    run]
    [pre-remove        pre-remove    0.117.0-r1         false    run]
    [pre-remove        pre-remove    0.117.0-1          false    run]
    [pre-remove        pre-remove    1.0.0-1            false    run]
    # Default post-install (RPM, Alpine, Arch Linux)
    [post-install      post-install  '1'                false    run]
    [post-install      post-install  0.117.0-r1         false    run]
    [post-install      post-install  0.117.0-1          false    run]
  ]
  for c in $action_cases {
    run-container $image $expanded_scripts $runner_mount $action_code [
      fixture $c.script $c.target $c.action ($c.shells_d | into string) $c.expected
    ] $'($c.script) action "($c.action)" shells.d=($c.shells_d)'
  }
  run-container $image $expanded_scripts $runner_mount $arch_wrap_code [] 'arch .INSTALL wrap'
  let case_count = ($scenarios | length) * 2 + ($action_cases | length) + 1
  print $'Passed ($case_count) package hook checks on ($image)'
}
