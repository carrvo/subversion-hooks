#!/bin/bash
set -eu

# Run the dispatcher with a local log instead of writing to /var/log.
dispatcher="$(dirname "$0")/../svn-hook"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
sed 's|^LOG=.*|LOG=./hook.log|' "$dispatcher" > "$tmp/pre-commit"
cd "$tmp"
grep -Fxq 'LOG=./hook.log' pre-commit
mkdir pre-commit.d
cat > pre-commit.d/01-check <<'EOF'
#!/bin/bash
echo "checking transaction"
exit "$2"
EOF
cat > pre-commit.d/02-next <<'EOF'
#!/bin/bash
echo "next hook" >> ran
EOF
chmod +x pre-commit.d/*

status=0
bash ./pre-commit repo 37 </dev/null 2>client || status=$?
[[ $status == 37 && ! -e ran ]]
grep -Fxq '37 ./pre-commit.d/01-check' client
grep -Fxq 'checking transaction' client
grep -Fxq 'checking transaction' hook.log

# A successful hook should still let the next one run.
bash ./pre-commit repo 0 </dev/null 2>client
grep -Fxq 'next hook' ran

# A logging failure must not mask a failing hook or pass a successful one.
rm hook.log ran
mkdir hook.log
status=0
bash ./pre-commit repo 37 </dev/null 2>client || status=$?
[[ $status == 37 && ! -e ran ]]
status=0
bash ./pre-commit repo 0 </dev/null 2>client || status=$?
[[ $status != 0 && ! -e ran ]]
