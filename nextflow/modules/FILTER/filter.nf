process FILTER {
    label 'filter'
    tag "$pair_id"
    module = [ params.bcfToolsVersion, params.samToolsVersion ]

    input:
    tuple val(meta), path(file)

    output:
    tuple val(meta), path(vcf)

    shell:

    file="${file}"
    sampleId="${meta.dataId}"
    vcf="${meta.dataId}.${meta.build}.DPfiltered.vcf.gz"

    template 'filter.sh'

    stub:

    vcf="${meta.dataId}.${meta.build}.DPfiltered.vcf.gz"
 
    """
    touch "${vcf}"
    """
}
