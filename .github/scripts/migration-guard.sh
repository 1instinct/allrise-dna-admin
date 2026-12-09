#!/usr/bin/env bash
# CI-only migration guard. Runs against a throwaway Postgres, never against Heroku.
#   1. loads the committed db/schema.rb into a fresh database
#   2. fails if any migration is pending that is not listed in KNOWN_PENDING
#      (pre-existing drift is listed, not hidden; remove entries as they are applied to schema.rb)
#   3. runs db:migrate, then a db:rollback / db:migrate round trip (a rollback that
#      is not possible, e.g. an irreversible migration, is a warning, not a failure)
#   4. fails if the migrated schema differs from the committed schema.rb by more
#      changed lines than SCHEMA_DIFF_BASELINE
# Env: RAILS_CMD (default "bundle exec rails"), KNOWN_PENDING, SCHEMA_DIFF_BASELINE.
set -uo pipefail

RAILS=${RAILS_CMD:-bundle exec rails}
KNOWN_PENDING=${KNOWN_PENDING:-}
BASELINE=${SCHEMA_DIFF_BASELINE:-0}
TMP=${RUNNER_TEMP:-/tmp}

export DATABASE_NAME=migration_guard
if [ -n "${DATABASE_URL:-}" ]; then
  export DATABASE_URL="${DATABASE_URL%/*}/${DATABASE_NAME}"
fi

$RAILS db:drop db:create db:schema:load || { echo "::error::could not load db/schema.rb into a fresh database"; exit 1; }
cp db/schema.rb "$TMP/schema.committed.rb"

pending=$($RAILS db:migrate:status | awk '$1=="down"{print $2}' | tr '\n' ' ')
echo "Migrations not in db/schema.rb: ${pending:-none}"

unknown=""
for v in $pending; do
  case " $KNOWN_PENDING " in *" $v "*) ;; *) unknown="$unknown $v" ;; esac
done
if [ -n "$unknown" ]; then
  echo "::error::Pending migrations not in db/schema.rb and not in KNOWN_PENDING:$unknown. Run the migration locally and commit the updated db/schema.rb."
  exit 1
fi
for v in $KNOWN_PENDING; do
  case " $pending " in *" $v "*) ;; *) echo "::error::KNOWN_PENDING lists $v but it is no longer pending; remove it from ci.yml."; exit 1 ;; esac
done

$RAILS db:migrate || { echo "::error::db:migrate failed"; exit 1; }

step=$(echo "$pending" | wc -w | tr -d ' ')
[ "$step" -eq 0 ] && step=1
[ "$step" -gt 5 ] && step=5
if $RAILS db:rollback STEP="$step"; then
  $RAILS db:migrate || { echo "::error::db:migrate failed after a rollback of $step step(s)"; exit 1; }
  echo "Round trip (rollback STEP=$step, migrate) passed."
else
  echo "::warning::db:rollback STEP=$step failed (irreversible migration?); round trip skipped."
  $RAILS db:migrate || { echo "::error::db:migrate failed after a failed rollback"; exit 1; }
fi

diff "$TMP/schema.committed.rb" db/schema.rb > "$TMP/schema.diff"
changed=$(grep -c '^[<>]' "$TMP/schema.diff")
cp "$TMP/schema.committed.rb" db/schema.rb
echo "Changed schema.rb lines after migrating: $changed (baseline $BASELINE)"
if [ "$changed" -gt "$BASELINE" ]; then
  head -60 "$TMP/schema.diff"
  echo "::error::db/schema.rb is out of date with the migrations ($changed changed lines, baseline $BASELINE)."
  exit 1
fi
