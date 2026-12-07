# Sourced by script/check and script/serve: runs Jekyll on any local Ruby version.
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

jekyll_run() {
  if (( ruby_major < 4 )); then
    bundle check >/dev/null || bundle install
    bundle exec appraisal install
    bundle exec appraisal ${APPRAISAL:-} jekyll "$@"
  else
    local gemfile
    gemfile=$(mktemp -d)/Gemfile
    trap 'rm -rf "$(dirname "$gemfile")"' EXIT
    cat > "$gemfile" <<EOF
eval_gemfile "$PWD/Gemfile"
%w[bigdecimal ostruct csv base64 logger json observer].each { |g| gem g }
EOF
    BUNDLE_GEMFILE="$gemfile" bundle install --quiet
    BUNDLE_GEMFILE="$gemfile" bundle exec jekyll "$@"
  fi
}
