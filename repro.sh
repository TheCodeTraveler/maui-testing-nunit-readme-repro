#!/usr/bin/env bash
# usage: ./repro.sh <bug|nunit-4.4.0|control|fix> <simulator id>
set -uo pipefail
cd "$(dirname "$0")" || exit
job=$1
udid=$2
mkdir -p logs

# After a crash, macOS asks whether to reopen windows, and the next start of the app waits for an answer.
defaults write com.companyname.repro ApplePersistenceIgnoreState -bool YES

unexpected=0

# A build left over from another job would mix the two test frameworks.
rm -rf bin obj

# run <maccatalyst|ios>
run() {
	local platform=$1
	local device=()
	if [ "$platform" = ios ]; then
		device=(--device "$udid")
	fi
	log="logs/$job-$platform.log"
	dotnet test -f "net11.0-$platform" ${device[@]+"${device[@]}"} > "$log" 2>&1
	code=$?
	# On a GitHub runner the SDK colors its output, and the codes would hide words from the checks.
	LC_ALL=C sed $'s/\033\\[[0-9;]*m//g' "$log" > "$log.plain" && mv "$log.plain" "$log"
	echo
	echo "dotnet test -f net11.0-$platform => exit code $code"
	grep -aE 'PlatformNotSupportedException|add_CancelKeyPress|did not report any test results|Zero tests ran|Test run summary|^  (error|total|failed|succeeded):' "$log" | sed -E 's/^.*(Error running tests)/\1/' | head -n 8
}

# expect <description> <command>...
expect() {
	local description=$1
	shift
	if "$@"; then
		echo "  ok: $description"
	else
		echo "  NOT AS EXPECTED: $description"
		tail -n 60 "$log"
		unexpected=1
	fi
}

exited_with() { [ "$code" -eq "$1" ]; }
failed() { [ "$code" -ne 0 ]; }
printed() { grep -aqF -- "$1" "$log"; }

# apply <patch>: the project goes back to how it was when the script ends
apply() {
	cp Repro.csproj logs/Repro.csproj.original
	cp MauiProgram.cs logs/MauiProgram.cs.original
	cp Test1.cs logs/Test1.cs.original
	trap 'cp logs/Repro.csproj.original Repro.csproj; cp logs/MauiProgram.cs.original MauiProgram.cs; cp logs/Test1.cs.original Test1.cs' EXIT
	patch -p1 < "$1" || exit 1
}

one_test_passed() {
	expect "dotnet test returns 0" exited_with 0
	expect "the test passed" printed "succeeded: 1"
}

case $job in
	bug)
		apply readme.patch
		run maccatalyst
		expect "dotnet test fails" failed
		expect "Console.CancelKeyPress is not supported" printed "add_CancelKeyPress"

		run ios
		expect "dotnet test fails" failed
		expect "no test result arrives" printed "Test app did not report any test results"
		;;
	nunit-4.4.0)
		# The README's NUnit version with an adapter that works.
		apply fix.patch
		sed -i.bak 's/"NUnit" Version="5.1.0"/"NUnit" Version="4.4.0"/' Repro.csproj
		rm Repro.csproj.bak
		expect "the project uses NUnit 4.4.0" grep -q '"NUnit" Version="4.4.0"' Repro.csproj
		run maccatalyst
		one_test_passed
		run ios
		expect "dotnet test fails" failed
		expect "no test result arrives" printed "Test app did not report any test results"
		;;
	control)
		# The template as it comes, with MSTest.
		run maccatalyst
		one_test_passed
		run ios
		one_test_passed
		;;
	fix)
		apply fix.patch
		run maccatalyst
		one_test_passed
		run ios
		one_test_passed
		;;
	*)
		echo "unknown job: $job"
		exit 64
		;;
esac

exit $unexpected
