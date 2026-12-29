process CONVERT {
    tag "$pair_id"
    module = [ params.arrayAsVcfVersion, params.htsLibVersion ]

    input:
    tuple val(meta), path(oafile)

    output:
    tuple val(meta), path(vcf)

    shell:
    sampleId="${meta.dataId}"
    oafile="${oafile}"
    vcf="${meta.dataId}.converted.vcf.gz"
    
    template 'convert.sh'

    stub:
    vcf="${meta.dataId}.converted.vcf.gz"
    """
    touch "${vcf}"
    """
}
