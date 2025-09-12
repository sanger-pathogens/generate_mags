include { BINNING } from './modules/metawrap.nf'

// Parameters (hardcoded test data)
params.sample_id = "ERR7738937"
params.assembly  = "/data/pam/team230/cc52/scratch/dev_tests/mags_maker/binning_determinism/test_input/ERR7738937_normal/final_assembly.fasta"
params.reads_r1  = "/data/pam/team230/cc52/scratch/dev_tests/mags_maker/binning_determinism/test_input/ERR7738937_normal/ERR7738937_normal_clean_1.fastq.gz"
params.reads_r2  = "/data/pam/team230/cc52/scratch/dev_tests/mags_maker/binning_determinism/test_input/ERR7738937_normal/ERR7738937_normal_clean_2.fastq.gz"

// Channels
reads_ch = Channel.of(
    tuple(params.sample_id, file(params.reads_r1), file(params.reads_r2))
)

assembly_ch = Channel.of(file(params.assembly))

// Workflow
workflow {
    BINNING(reads_ch, assembly_ch)
}