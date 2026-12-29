process LIFTOVER {
    label 'liftover'
    tag "$pair_id"
    module = [ params.picardVersion, params.htsLibVersion ]

    input:
    tuple val(meta), path(file)

    output:
    tuple val(meta), path(vcf)

    shell:

    file="${file}"
    sampleId="${meta.dataId}"
    vcf="${meta.dataId}.${params.build}.vcf.gz"

    template 'liftover.sh'

    stub:

    vcf="${meta.dataId}.${params.build}.vcf.gz"
 
    """
    touch "${vcf}"

    """
}
