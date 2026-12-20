set -eu
cd proba
"$G" --headless --editor --import --path . > ../import.log 2>&1
for name in map measure sequence hunt sprint trail feeling progression
do
 "$G" --headless --path . --fixed-fps 60 --quit-after 200 "probe_tests/$name.tscn" > "../$name.log" 2>&1
 tail -1 "../$name.log"
done
"$G" --headless --path . --export-release Web "$W/web/index.html" > ../web.log 2>&1
cd ..
if grep -E 'ERROR|FAIL|WARNING|SCRIPT ERROR' import.log web.log measure.log map.log sequence.log hunt.log sprint.log trail.log feeling.log progression.log ; then exit 1; fi
grep -q 'TEST 1543 checks, 0 failed' sequence.log
grep -q 'HUNT .* checks, 0 failed' hunt.log
grep -q "SPRINT .* checks, 0 failed" sprint.log
grep -q "TRAIL .* checks, 0 failed" trail.log
grep -q "FEELING .* checks, 0 failed" feeling.log
grep -q "PROGRESSION .* checks, 0 failed" progression.log
python3 pack.py
