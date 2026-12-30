#!/bin/bash
 
set -eu

# ------------------------
# HELP FUNCTION
# ------------------------
function print_help() {
cat <<EOF

	./autotest.sh [options]
 test wrapper

Usage:
	./autotest.sh [options]

Options:
	-p, --pullrequestid NR
	-h, --help				Show this help message

Examples:
	# Run all tests
	./autotest.sh -p NR
EOF
}

# ------------------------
# ARGUMENT PARSING
# ------------------------
while [[ $# -gt 0 ]]; do
	case "${1}" in
		-p|--pullrequestid)
			PULLREQUEST="${2}"
			shift 2
			;;
		-h|--help)
			print_help
			exit 0
			;;
		*)
			echo "Unknown argument: ${1}"
			exit 1
			;;
	esac
done

if [[ -z "${PULLREQUEST:-}" ]]
then
	echo "Error: -p/--pullrequestid is required." >&2
	print_help
	exit 1
fi

#
## functions
#

# Write into TRACKER file for test report layout.
record_result() {
	local truth_set="${1}" check="${2}" status="${3}" reason="${4:-}"
	printf '%s\t%s\t%s\t%s\n' "${truth_set}" "${check}" "${status}" "${reason}" >> "${TRACKER}"
	if [[ "${status}" == 'PASS' ]]
	then
		pass=$(( pass + 1 ))
	else
		fail=$(( fail + 1 ))
	fi
}

print_report() {
	local line=$(printf '%.0s=' {1..100})

	echo ""
	echo "========= CONCORDANCECHECK TEST REPORT ========="
	echo ""
	{
		printf '%s\t%s\t%s\t%s\n' 'TRUTH SET' 'CHECK' 'STATUS' 'REASON'
		# Shorten to 45 characters
		while IFS=$'\t' read -r ts check status reason
		do
			printf '%s\t%s\t%s\t%s\n' "${ts:0:45}" "${check}" "${status}" "${reason}"
		done < "${TRACKER}"
	} | column -t -s $'\t'
	echo ""
	echo "${line}"
	echo "Total: $(( pass + fail ))   PASS: ${pass}   FAIL: ${fail}"
}


compare_results_dirs() {
	truth_dir="${1}"
	compare_dir="${2}"
	logs_dir="${3}"
	error=0

	if [[ ! -d "${truth_dir}" || ! -d "${compare_dir}" ]]; then
		record_result 'ALL' 'directories' 'FAIL' 'truth or results dir missing'
		return 1
	fi

	for truth_set_dir in "${truth_dir}"/*/; do
		[[ -d "${truth_set_dir}" ]] || continue

		truth_set=$(basename "${truth_set_dir}")

		echo "Checking truth set: ${truth_set}"

		# Compare .sample and .variants files, if present
		for file1 in "${truth_set_dir}"/*.{sample,variants}; do
			[[ -f "${file1}" ]] || continue

			filename=$(basename "${file1}")
			check=".${filename##*.}"
			file2="${compare_dir}/${filename}"

			if [[ ! -f "${file2}" ]]; then
				record_result "${truth_set}" "${check}" 'FAIL' 'missing in results dir.'
				error=1
				continue
			fi

			# Strip columns from .sample files before comparing
			if [[ "${file1}" == *.sample ]]; then
				strippedf1="${WORKDIR}/tmp/1.${filename}.stripped"
				strippedf2="${WORKDIR}/tmp/2.${filename}.stripped"

				cut -f3-$(($(head -1 "${file1}" | awk -F'\t' '{print NF}') - 3)) \
					"${file1}" > "${strippedf1}"

				cut -f3-$(($(head -1 "${file2}" | awk -F'\t' '{print NF}') - 3)) \
					"${file2}" > "${strippedf2}"

				file1="${strippedf1}"
				file2="${strippedf2}"
			fi

			if diff -q "${file1}" "${file2}" > /dev/null; then
				record_result "${truth_set}" "${check}" 'PASS'
			else
				record_result "${truth_set}" "${check}" 'FAIL' 'files differ'
				error=1
			fi
		done

		# Run optional validate.sh
		if [[ -f "${truth_set_dir}/validate.sh" ]]; then
			echo "Running additional validation for ${truth_set}..."

			if bash "${truth_set_dir}/validate.sh" \
				"${truth_set_dir}" \
				"${compare_dir}" \
				"${logs_dir}" \
				"${TRACKER}"; then
				echo "${truth_set}: Validation passed."
			else
				echo "${truth_set}: Validation failed."
				error=1
			fi
		fi
	done

	if [ "${error}" -ne 0 ]; then
		echo "Test failed!!"
		return "${error}"
	else
		echo "Test succeeded!!"
		return "${error}"
	fi
	return "${error}"
}

#
##main
#

pipeline='ConcordanceCheck'
host=$(hostname -s)

if [[ "${host}" == "talos" ]]
then
	TMPDIR="tmp08"
	SLEEP=5
elif [[ "${host}" == "hyperchicken" ]]
then
	TMPDIR="tmp09"
	SLEEP=15
else
	echo "No valid host to run Jenkins."
	exit 1
fi

TMPDIRECTORY="/groups/umcg-atd/${TMPDIR}"
WORKDIR="${TMPDIRECTORY}/tmp/${pipeline}/betaAutotest"
TEMP="${WORKDIR}/temp"

## cleanup data to get new data
echo "cleaning up.."
rm -rvf "${WORKDIR}"

echo "new pull request for ConcordanceCheck"
rm -rf "${WORKDIR}/jobs"
rm -rf "${WORKDIR}/results/*"
rm -rf "/tmp/${pipeline}"

echo "Create workdirs"
mkdir -p "${WORKDIR}/jobs"
mkdir -p "${WORKDIR}/results"
mkdir -p "${WORKDIR}/ngs"
mkdir -p "${WORKDIR}/logs/${pipeline}"
mkdir -p "${WORKDIR}/tmp"
mkdir -p "${WORKDIR}/samplesheets/archive"

cd "${WORKDIR}"
git clone "https://github.com/molgenis/${pipeline}.git"

cd "${pipeline}" || exit

git fetch --tags --progress "https://github.com/molgenis/${pipeline}/" +refs/pull/*:refs/remotes/origin/pr/*
COMMIT=$(git rev-parse refs/remotes/origin/pr/${PULLREQUEST}/merge^{commit})
git checkout -f "${COMMIT}"
cd "${WORKDIR}/${pipeline}"

mv nextflow ../

## copy samplesheets to ${TMPDIRECTORY}/samplesheets/
cp -v "${WORKDIR}/nextflow/test/samplesheets/"*".sampleId.txt" "${WORKDIR}/samplesheets/"

rm -rf "${WORKDIR}/logs/${pipeline}"

echo "Now starting the pipeline"
module load nextflow
module load ${pipeline}/betaAutotest

perl -pi -e "s|/groups/umcg-atd/tmp08|/groups/umcg-atd/${TMPDIR}/|g" "${WORKDIR}/samplesheets/"*.txt
perl -pi -e "s|sleep 15|sleep ${SLEEP}|g" "${WORKDIR}"/ConcordanceCheck/bin/ConcordanceCheck.sh
perl -pi -e 's|\${GROUP}-ateambot|umcg-molgenis|g' "${WORKDIR}"/ConcordanceCheck/etc/sharedConfig.cfg
perl -pi -e 's|\${ConcordanceCheckVersion}|ConcordanceCheck/betaAutotest|g' "${WORKDIR}"/ConcordanceCheck/bin/ConcordanceCheck.sh

# Set starttime, with a max runtime op 30min
all_done=false
max_runtime=1800
start_time=$(date +%s)

#submit tests
"${WORKDIR}"/ConcordanceCheck/bin/ConcordanceCheck.sh -g umcg-atd -w "${WORKDIR}" 2>&1 | tee -a "${WORKDIR}/tmp/ConcordanceCheck.log"

## wait until results files are there
job_ids=($(grep 'Submitted batch job' "${WORKDIR}/tmp/ConcordanceCheck.log" | awk '{print $4}'))
echo "Monitoring ${#job_ids[@]} Slurm jobs..."

while [ "${all_done}" = false ]; do
	all_done=true

	# Check timeout
	now=$(date +%s)
	runtime=$((now - start_time))
	kill_jobs=false

	if (( runtime >= max_runtime )); then
			echo "ERROR: Maximum wait time of 30 minutes reached."
			echo "Start cancelling jobs..."
			kill_jobs=true
	fi

	for job_id in "${job_ids[@]}"; do
		if [[ "${kill_jobs}" == 'true' ]]; then
			echo "scancel ${job_id}"
			scancel "${job_id}" 2>/dev/null || true
		else
			# Get job state from sacct
			state=$(sacct -j "${job_id}" --format=State --noheader | head -n 1 | awk '{print $1}')

			case "${state}" in
				COMPLETED|FAILED|CANCELLED|TIMEOUT|NODE_FAIL)
				echo "Job ${job_id} finished with state: ${state}"
					;;
					"")
						echo "Job ${job_id} not found yet (might still be starting up?)"
						all_done=false
					;;
					*)
						echo "Job ${job_id} is still active with state: ${state}"
						all_done=false
					;;
			esac
		fi
	done

	if [ "${all_done}" = false ]; then
		echo "Runtime: ${runtime} < max_time: ${max_runtime}, Waiting 15 seconds before next check..."
		sleep 15
		echo ""
	elif [[ "${kill_jobs}" == "true" ]]; then
		echo 'ERROR: autotest stopped'
		exit 1
	fi
done

echo "All jobs have finished."

# Set report defaults
TRACKER="${WORKDIR}/logs/tracker.tsv"
pass=0
fail=0

#check output content in trueSet and results dir.
compare_results_dirs "${WORKDIR}/nextflow/test/trueSet/" "${WORKDIR}/results/" "${TMPDIRECTORY}/logs/concordance" "${TRACKER}"

#print test report using ${TRACKER}
print_report

exit 0
