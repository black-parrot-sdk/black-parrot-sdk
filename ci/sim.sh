#!/bin/bash
# Runs every program in a list on a simulator and checks that it passed.
#
#   ci/sim.sh <dromajo|spike> <list> <riscv-dir> <log-dir>
#
# Each list line is "<suite>/<program> [cores [text]]" (cores defaults to 1);
# the program is <riscv-dir>/<suite>/<program>.riscv. A program passes when it
# exits 0 and prints the BlackParrot finish line "[CORE<n> FSH] PASS" (and no
# FAIL), and the text if there is one. Every program runs; the script fails at
# the end if any failed.
#
# A line "# <dromajo|spike>: <options>" gives that simulator options for the
# programs after it, such as the BlackParrot configuration they expect.
set -uo pipefail

sim=$1 list=$2 riscv_dir=$3 log_dir=$4
timeout=${SIM_TIMEOUT:-30m}

mkdir -p "$log_dir"
failed=()
total=0
opts=()
while read -r prog cores text; do
    if [ "$prog" = "#" ] && [ "$cores" = "$sim:" ]; then
        read -ra opts <<< "$text"
        continue
    fi
    case $prog in ''|'#'*) continue ;; esac
    cores=${cores:-1}
    total=$((total + 1))
    elf=$riscv_dir/$prog.riscv
    log=$log_dir/${prog//\//_}-$cores.log
    case $sim in
        dromajo) cmd=(dromajo "--ncpus=$cores" ${opts[@]+"${opts[@]}"} "$elf") ;;
        spike)   cmd=(spike "-p$cores" ${opts[@]+"${opts[@]}"} "$elf") ;;
        *)       echo "unknown simulator: $sim"; exit 2 ;;
    esac
    if [ ! -f "$elf" ]; then
        echo "MISSING $prog ($elf)" | tee "$log"
        failed+=("$prog")
        continue
    fi
    # stdin from /dev/null: dromajo reads stdin (its console), which would
    # otherwise eat lines of the list this loop reads
    timeout "$timeout" "${cmd[@]}" < /dev/null > "$log" 2>&1
    rc=$?
    if [ $rc -eq 0 ] && ! grep -qF -- "$text" "$log"; then
        echo "FAIL $prog ($cores cores): didn't print \"$text\""
        failed+=("$prog-$cores")
    elif [ $rc -eq 0 ] && grep -q 'CORE.*FSH.*PASS' "$log" && ! grep -q 'CORE.*FSH.*FAIL' "$log"; then
        echo "PASS $prog ($cores cores)"
    else
        echo "FAIL $prog ($cores cores, exit $rc): ${cmd[*]}"
        tail -n 20 "$log" | sed 's/^/    /'
        failed+=("$prog-$cores")
    fi
done < "$list"

echo "$((total - ${#failed[@]}))/$total passed on $sim ($(basename "$list" .list))"
if [ ${#failed[@]} -gt 0 ]; then
    printf 'failed: %s\n' "${failed[@]}"
    exit 1
fi
