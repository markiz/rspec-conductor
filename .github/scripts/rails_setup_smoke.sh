#!/usr/bin/env bash
set -euo pipefail

# Print each command (with variables expanded) to stderr before it runs.
set -x

# ActiveSupport 6.1 references Logger at load time before requiring "logger" on
# some Ruby versions (notably Ruby 2.6). Preload it for every Ruby process,
# including the generated app's bin/rails and rspec-conductor workers.
export RUBYOPT="${RUBYOPT:+$RUBYOPT }-rlogger"

# End-to-end smoke test for the Rails database rake tasks.
#
# It creates a disposable multi-database Rails app in a temp directory, runs
# `rspec_conductor:setup[2]` for both workers, verifies the generated databases
# and seed rows, and finally runs rspec-conductor against specs that read those
# rows.
#
# Usage:
#   RAILS_VERSION='~> 8.1.0' .github/scripts/rails_setup_smoke.sh
#
# RAILS_VERSION may be an exact version or a requirement. DB_COUNT defaults to 2.

RAILS_VERSION="${RAILS_VERSION:-8.1.4.1}"
DB_COUNT="${DB_COUNT:-2}"
SECRET_KEY_BASE="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"
WORK_DIR="$(mktemp -d "${RUNNER_TEMP:-/tmp}/rspec-conductor-rails-smoke.XXXXXX")"
APP_DIR="$WORK_DIR/smoke_app"

cleanup() {
  status=$?
  if [ "$status" -ne 0 ]; then
    echo "Smoke test failed. Workspace: $WORK_DIR" >&2
    if [ -d "$APP_DIR/storage" ]; then
      ls -1 "$APP_DIR"/storage/*.sqlite3 2>/dev/null || true
    fi
  else
    rm -rf "$WORK_DIR"
  fi
  exit "$status"
}
trap cleanup EXIT

echo "Resolving Rails ${RAILS_VERSION} with Bundler..."
BOOTSTRAP_DIR="$WORK_DIR/bootstrap"
mkdir -p "$BOOTSTRAP_DIR"

cat > "$BOOTSTRAP_DIR/Gemfile" <<RUBY
source "https://rubygems.org"
gem "rails", "$RAILS_VERSION"
RUBY

(
  cd "$BOOTSTRAP_DIR"
  BUNDLE_GEMFILE="$BOOTSTRAP_DIR/Gemfile" bundle install
)

RESOLVED_RAILS_VERSION="$(
  cd "$BOOTSTRAP_DIR"
  BUNDLE_GEMFILE="$BOOTSTRAP_DIR/Gemfile" bundle exec ruby -e 'require "rails"; puts Rails.version'
)"

echo "Generating Rails app with Rails ${RESOLVED_RAILS_VERSION}..."
(
  cd "$WORK_DIR"
  BUNDLE_GEMFILE="$BOOTSTRAP_DIR/Gemfile" bundle exec rails new "$APP_DIR" \
    --minimal \
    --skip-git \
    --skip-bundle \
    --skip-test \
    --skip-system-test \
    --database=sqlite3
)

{
  printf '\n'
  printf 'gem "rspec-conductor", path: "%s"\n' "$REPO_ROOT"
  printf 'gem "rspec"\n'
} >> "$APP_DIR/Gemfile"

echo "Installing app dependencies..."
(
  cd "$APP_DIR"
  BUNDLE_GEMFILE="$APP_DIR/Gemfile" bundle install
)

mkdir -p "$APP_DIR/storage" "$APP_DIR/db/animals_migrate"

cat > "$APP_DIR/config/database.yml" <<'YAML'
default: &default
  adapter: sqlite3
  timeout: 5000

development:
  <<: *default
  database: storage/development.sqlite3

test:
  primary:
    <<: *default
    database: storage/test<%= ENV["TEST_ENV_NUMBER"] %>.sqlite3
  animals:
    <<: *default
    database: storage/animals_test<%= ENV["TEST_ENV_NUMBER"] %>.sqlite3
    migrations_paths: db/animals_migrate

production:
  <<: *default
  database: storage/production.sqlite3
YAML

cat >> "$APP_DIR/config/environments/test.rb" <<'RUBY'

Rails.application.configure do
  config.active_record.maintain_test_schema = false
end
RUBY

cat > "$APP_DIR/db/schema.rb" <<'RUBY'
schema = if ActiveRecord::VERSION::MAJOR >= 7
  ActiveRecord::Schema[ActiveRecord::VERSION::STRING.to_f]
else
  ActiveRecord::Schema
end

schema.define(version: 1) do
  create_table "widgets", force: :cascade do |t|
    t.string "name", null: false
  end
end
RUBY

cat > "$APP_DIR/db/animals_schema.rb" <<'RUBY'
schema = if ActiveRecord::VERSION::MAJOR >= 7
  ActiveRecord::Schema[ActiveRecord::VERSION::STRING.to_f]
else
  ActiveRecord::Schema
end

schema.define(version: 1) do
  create_table "animals", force: :cascade do |t|
    t.string "name", null: false
  end
end
RUBY

cat > "$APP_DIR/app/models/animals_record.rb" <<'RUBY'
class AnimalsRecord < ApplicationRecord
  self.abstract_class = true

  connects_to database: { writing: :animals, reading: :animals }
end
RUBY

cat > "$APP_DIR/app/models/widget.rb" <<'RUBY'
class Widget < ApplicationRecord
end
RUBY

cat > "$APP_DIR/app/models/animal.rb" <<'RUBY'
class Animal < AnimalsRecord
end
RUBY

cat > "$APP_DIR/db/seeds.rb" <<'RUBY'
Widget.create!(name: "primary")
Animal.create!(name: "animals")
RUBY

mkdir -p "$APP_DIR/spec"

cat > "$APP_DIR/spec/spec_helper.rb" <<'RUBY'
ENV["RAILS_ENV"] = "test"

require "rspec"
require_relative "../config/environment"
RUBY

cat > "$APP_DIR/spec/primary_database_spec.rb" <<'RUBY'
require_relative "spec_helper"

RSpec.describe "primary database" do
  it "reads the primary seed" do
    expect(Widget.pluck(:name)).to eq(["primary"])
  end
end
RUBY

cat > "$APP_DIR/spec/animals_database_spec.rb" <<'RUBY'
require_relative "spec_helper"

RSpec.describe "animals database" do
  it "reads the animals seed" do
    expect(Animal.pluck(:name)).to eq(["animals"])
  end
end
RUBY

echo "Setting up ${DB_COUNT} parallel test databases..."
(
  cd "$APP_DIR"
  env -u TEST_ENV_NUMBER \
    RAILS_ENV=test \
    RSPEC_CONDUCTOR_FIRST_IS_1=1 \
    SECRET_KEY_BASE="$SECRET_KEY_BASE" \
    BUNDLE_GEMFILE="$APP_DIR/Gemfile" \
    bin/rails "rspec_conductor:setup[$DB_COUNT]"
)

echo "Verifying database files..."
shopt -s nullglob
db_files=("$APP_DIR"/storage/*.sqlite3)
expected_files=$((DB_COUNT * 2))

if [ "${#db_files[@]}" -ne "$expected_files" ]; then
  echo "Expected ${expected_files} SQLite files, found ${#db_files[@]}: ${db_files[*]}" >&2
  exit 1
fi

for n in $(seq 1 "$DB_COUNT"); do
  for file in "test${n}.sqlite3" "animals_test${n}.sqlite3"; do
    if [ ! -f "$APP_DIR/storage/$file" ]; then
      echo "Missing expected database file: $file" >&2
      exit 1
    fi
  done
done

for file in test.sqlite3 animals_test.sqlite3; do
  if [ -e "$APP_DIR/storage/$file" ]; then
    echo "Unexpected un-numbered database file: $file" >&2
    exit 1
  fi
done

cat > "$WORK_DIR/check_databases.rb" <<'RUBY'
require "sqlite3"

count = Integer(ENV.fetch("DB_COUNT"))
files = []
(1..count).each { |n| files << "test#{n}.sqlite3" << "animals_test#{n}.sqlite3" }

files.each do |file|
  path = File.join("storage", file)
  table = file.include?("animals") ? "animals" : "widgets"

  abort "missing #{path}" unless File.file?(path)

  db = SQLite3::Database.new(path)
  rows = db.get_first_value("SELECT COUNT(*) FROM #{table}")
  db.close

  abort "#{path}: expected 1 row in #{table}, got #{rows.inspect}" unless rows == 1
end
RUBY

(
  cd "$APP_DIR"
  DB_COUNT="$DB_COUNT" BUNDLE_GEMFILE="$APP_DIR/Gemfile" bundle exec ruby "$WORK_DIR/check_databases.rb"
)

echo "Running rspec-conductor against the generated app..."
(
  cd "$APP_DIR"
  env -u TEST_ENV_NUMBER \
    RAILS_ENV=test \
    RSPEC_CONDUCTOR_FIRST_IS_1=1 \
    SECRET_KEY_BASE="$SECRET_KEY_BASE" \
    BUNDLE_GEMFILE="$APP_DIR/Gemfile" \
    bundle exec rspec-conductor \
      -w "$DB_COUNT" \
      --postfork-require spec/spec_helper.rb \
      spec
)

echo "Rails setup smoke test passed."
