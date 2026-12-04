#!/usr/bin/env bash
# Build the site and check internal links the way the CI `build` job does
# (.github/workflows/ci.yml). Builds into a temp dir, so a running
# `jekyll serve` and the repo's Gemfile stay untouched.
#
# Ruby 4 no longer bundles some gems Jekyll needs and breaks appraisal and
# html-proofer 4.4, so on Ruby 4 this builds via a temp Gemfile that adds
# them, without appraisal. html-proofer 5 is used on every Ruby (CI pins 4.4;
# the internal-link checks are the same).
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
cd "$repo"

export GEM_HOME="${GEM_HOME:-$HOME/gems}"
export PATH="$GEM_HOME/bin:$PATH"
export JEKYLL_ENV=production

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
printf -- '---\nbaseurl: \n' > "$tmp/_config_ci.yml"
build=(jekyll build --future --config "$tmp/_config_ci.yml,_config.yml" -d "$tmp/site")

ruby_major="$(ruby -e 'print RUBY_VERSION.split(".").first')"
echo "Ruby $(ruby -e 'print RUBY_VERSION')"

if (( ruby_major < 4 )); then
  bundle install --quiet
  bundle exec appraisal install
  bundle exec appraisal "${build[@]}"
else
  cat > "$tmp/Gemfile" <<EOF
eval_gemfile "$repo/Gemfile"
%w[bigdecimal ostruct csv base64 logger json observer].each { |g| gem g }
EOF
  export BUNDLE_GEMFILE="$tmp/Gemfile"
  bundle install --quiet
  bundle exec "${build[@]}"
  unset BUNDLE_GEMFILE
fi

gem list -i html-proofer -v '>= 5' >/dev/null || gem install html-proofer --no-document
# Empty hrefs are allowed: the SMM/SGM result links get their href from JavaScript.
htmlproofer "$tmp/site" --disable-external --no-enforce-https --allow-missing-href
