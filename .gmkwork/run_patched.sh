#!/bin/bash
# run_patched.sh - patch the editor's CLR bit, then see whether it starts and what it shows.
set -u
cd "C:/Xybwa's Quest (Freebuff)/.gmkwork/cre8or-test" || exit 1
perl ../set32bit.pl Cre8or.exe Cre8or-32bit.exe || exit 1
echo "--- launching patched build ---"
./Cre8or-32bit.exe > run2.out 2>&1 &
sleep 15
echo "--- process state ---"
powershell -NoProfile -Command "Get-Process Cre8or-32bit -ErrorAction SilentlyContinue | Select-Object Id,MainWindowTitle,Responding | Format-List" 2>/dev/null
echo "--- captured output ---"
cat run2.out 2>/dev/null
echo "--- files it created ---"
ls -la | head -30
echo "--- stopping ---"
powershell -NoProfile -Command "Get-Process Cre8or-32bit -ErrorAction SilentlyContinue | Stop-Process -Force" 2>/dev/null
echo done
