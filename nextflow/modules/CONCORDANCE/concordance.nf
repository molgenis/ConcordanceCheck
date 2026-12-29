process CONCORDANCE {
    label 'concordance'
    tag "$pair_id"
    module = [ params.compareGenotypeCallsVersion, params.htsLibVersion ]

    publishDir "$params.output", mode: 'copy', overwrite: true

    input:
    tuple val(id), val(meta), path(files)

    output:
    tuple val(meta), path(sampleFile), path(variantFile)

    shell:

    vcf1 = "${files[0]}"
    vcf2 = "${files[1]}"
    sampleFile="${meta[0].fileprefix}.sample"
    variantFile="${meta[0].fileprefix}.variants"

    template 'concordance.sh'

    stub:

    sampleFile="${meta[0].fileprefix}.sample"
    variantFile="${meta[0].fileprefix}.variants"
    """
    touch "${sampleFile}"
    touch "${variantFile}"
    """
}
