# shellcheck shell=bash
# Sourced by script/screenshot and script/ueberlauf.
#   site_bauen   build the site into _site like script/serve (Jekyll 4, future posts included), its
#                output on stderr; returns non-zero when the build fails
site_bauen() {
  # In a subshell: jekyll.sh may set an EXIT trap of its own.
  ( source script/lib/jekyll.sh && APPRAISAL=jekyll-4 jekyll_run build --future ) >&2
}
