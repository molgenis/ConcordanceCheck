#!/usr/bin/env bash
set -euo pipefail

truth_dir="${1}"
compare_dir="${2}"
logs_dir="${3}"

filename="$(basename "${truth_dir}")"
work_dir="${truth_dir%%/nextflow/test/*}"

sample_file="${compare_dir}/${filename}.sample"
variants_file="${compare_dir}/${filename}.variants"

if [[ ! -f "${sample_file}" || ! -f "${variants_file}" ]]
then
	echo "Validation failed: ${sample_file} or ${variants_file} does not exist."
	exit 1
fi

duplicated_snps="$(zgrep -c '103504517' "${work_dir}/nextflow/test/vcfs/NA12878.GRCh37.duplicated_snps.vcf.gz" || true)"
results_snps="$(grep -c '103504517' "${variants_file}" || true)"
results_sample="$(awk -F'\t' 'NR==2 { print $4 }' "${sample_file}")"

if [[ "${duplicated_snps}" -eq 4 && "${results_snps}" -eq 1 &&  "${results_sample}" -eq 69 ]]
then
	echo "Test passed: expected NRs ${duplicated_snps}, ${results_snps} and ${results_sample} found."
	exit 0
else
	echo "Test failed: expected NRs are 4 and 1 and 69, but found ${duplicated_snps}, ${results_snps} and ${results_sample}."
	exit 1
fi