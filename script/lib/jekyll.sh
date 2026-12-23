# shellcheck shell=bash
# Sourced by script/check, script/serve and script/screenshot: runs Jekyll on Ruby 3.3 or newer (.ruby-version).
#   jekyll_run <jekyll args…>   on Ruby < 4: through appraisal, every appraisal in turn (jekyll 3 and 4)
#                               unless APPRAISAL names one; on Ruby 4: through a temp Gemfile
#
# CI runs Ruby 3.3 with appraisal. Ruby 4 no longer bundles gems Jekyll needs and breaks appraisal,
# so there the site builds through a temp Gemfile that adds them, without appraisal.
# Outside CI, gems go to ~/gems unless GEM_HOME says otherwise.

if [[ -z "${CI:-}" ]]; then
  export GEM_HOME="${GEM_HOME:-$HOME/gems}"
  export PATH="$GEM_HOME/bin:$PATH"
fi

ruby_major=$(ruby -e 'print RUBY_VERSION.split(".").first')

# The oldest Ruby CI runs is .ruby-version (CI's build job reads it too); older ones fail in the
# tests and in bundle install. Exits the sourcing script on an older Ruby.
ruby_min=$(cat "$(dirname "${BASH_SOURCE[0]}")/../../.ruby-version")
if ! ruby -e 'exit Gem::Version.new(RUBY_VERSION) >= Gem::Version.new(ARGV[0].strip.delete_prefix("ruby-"))' "$ruby_min"; then
  echo "script: Ruby $ruby_min or newer needed (.ruby-version), found $(ruby -e 'print RUBY_VERSION') at $(command -v ruby)" >&2
  exit 1
fi

jekyll_run() {
  if (( ruby_major < 4 )); then
    bundle check >/dev/null || bundle install
    bundle exec appraisal install
    bundle exec appraisal ${APPRAISAL:+"$APPRAISAL"} jekyll "$@"
  else
    local dir gemfile
    dir=$(mktemp -d)
    gemfile=$dir/Gemfile
    # Expanded now: the trap runs after this function returns, when its locals are gone.
    # shellcheck disable=SC2064
    trap "rm -rf '$dir'" EXIT
    cat > "$gemfile" <<EOF
eval_gemfile "$PWD/Gemfile"
%w[bigdecimal ostruct csv base64 logger json observer].each { |g| gem g }
EOF
    BUNDLE_GEMFILE="$gemfile" bundle install --quiet
    BUNDLE_GEMFILE="$gemfile" bundle exec jekyll "$@"
  fi
}
