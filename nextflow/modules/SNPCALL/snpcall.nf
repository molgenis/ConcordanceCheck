process SNPCALL {
    tag "$pair_id"
    module = [ params.bcfToolsVersion, params.samToolsVersion ]

    input:
    tuple val(meta), path(alignmentfile)

    output:
    tuple val(meta), path(vcf)

    shell:
    sampleId="${meta.dataId}"
    alignmentfile="${alignmentfile}"
    vcf="${meta.dataId}.called.sorted.vcf.gz"
    
    template 'snpcall.sh'

    stub:
    vcf="${meta.dataId}.called.sorted.vcf.gz"
    """
    touch "${vcf}"
    """
}
