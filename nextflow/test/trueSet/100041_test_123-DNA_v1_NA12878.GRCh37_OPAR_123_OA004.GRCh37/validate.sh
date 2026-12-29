#!/usr/bin/env bash
set -euo pipefail

truth_dir="${1}"
compare_dir="${2}"
logs_dir="${3}"
tracker="${4}"

filename="$(basename "${truth_dir}")"

failed_file="${logs_dir}/${filename}.ConcordanceCheck.failed"

expected_error="ERROR: The 'Call' column is empty"

if [[ ! -f "${failed_file}" ]]; then
	printf '%s\t%s\t%s\t%s\n' "${filename}" "Email-notify-Log" "FAIL" "${failed_file} does not exist." >> "${tracker}"
	exit 1
else
	printf '%s\t%s\t%s\t%s\n' "${filename}" "Email-Notify-Log" "FAIL" "${failed_file} does not exist." >> "${tracker}"
fi

if grep -Fq "${expected_error}" "${failed_file}"; then
	printf '%s\t%s\t%s\t%s\n' "${filename}" "validate.sh" "PASS" "Expected error found." >> "${tracker}"
	exit 0
else
	printf '%s\t%s\t%s\t%s\n' "${filename}" "validate.sh" "PASS" "expected error not found in ${failed_file}" >> "${tracker}"
	exit 1
fi