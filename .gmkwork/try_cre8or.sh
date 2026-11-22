#!/bin/bash
# try_cre8or.sh - extract the 2010 build into a scratch folder and see if it starts.
set -u
cd "C:/Xybwa's Quest (Freebuff)" || exit 1
rm -rf .gmkwork/cre8or-test
mkdir -p .gmkwork/cre8or-test
unzip -qo "CRE8OR/Cre8or_0_a_110708.zip" -d .gmkwork/cre8or-test
echo "--- extracted top level ---"
ls -1 .gmkwork/cre8or-test
cd .gmkwork/cre8or-test || exit 1
echo "--- launching Cre8or.exe ---"
./Cre8or.exe > run.out 2>&1 &
sleep 12
echo "--- process state after 12s ---"
powershell -NoProfile -Command "Get-Process Cre8or -ErrorAction SilentlyContinue | Select-Object Id,MainWindowTitle,Responding | Format-List" 2>/dev/null
echo "--- stdout/stderr captured ---"
cat run.out 2>/dev/null
echo "--- new files in folder ---"
ls -la | head -25
echo "--- stopping ---"
powershell -NoProfile -Command "Get-Process Cre8or -ErrorAction SilentlyContinue | Stop-Process -Force" 2>/dev/null
echo "done"
