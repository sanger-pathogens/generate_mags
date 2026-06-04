# generate_mags

[![Nextflow](https://img.shields.io/badge/nextflow%20DSL2-%E2%89%A521.04.0-23aa62.svg?labelColor=000000)](https://www.nextflow.io/)
[![run with docker](https://img.shields.io/badge/run%20with-docker-0db7ed?labelColor=000000&logo=docker)](https://www.docker.com/)
[![run with singularity](https://img.shields.io/badge/run%20with-singularity-1d355c.svg?labelColor=000000)](https://sylabs.io/docs/)

[[_TOC_]]

## Pipeline overview

**generate_mags** is a Nextflow DSL2 pipeline for generating Metagenome-Assembled Genomes (MAGs) from short-read metagenomic sequencing data. It is based on [MetaWRAP](https://github.com/bxlab/metaWRAP) and supports local FASTQ input as well as data retrieval from iRODS. For a more feature-rich MAG generation pipeline with additional assembly options, see [mags_maker](../mags_maker).

The pipeline runs five stages:

1. **QC** — adapter trimming and human read removal (TrimGalore + BMTagger).
2. **Assembly** — metagenomic assembly using MetaWRAP (metaSPAdes + MEGAHIT).
3. **Binning** — assembled contigs are binned using MetaBat2, MaxBin2, and CONCOCT.
4. **Bin refinement** — CheckM1 assesses bin quality; MetaWRAP consolidates bins from multiple binners.
5. **Bin reassembly** (optional) — high-quality bins are reassembled with SPAdes to improve contiguity.

:warning: By default, intermediate files are cleaned up automatically to save disk space. Use `--keep_*` options to retain specific outputs, as `-resume` will not be able to cache deleted files.

## Usage

### Quickstart

#### From source code

1. Clone this repository (including submodules):

   ```bash
   git clone --recurse-submodules <repo-url>
   cd generate_mags
   ```

2. To run with `docker`, use the `-profile docker` option:

   ```bash
   nextflow run main.nf \
       -profile docker \
       --manifest manifest.csv \
       --outdir my_output
   ```

   Other profiles are also supported (`singularity`).  
   :warning: If no profile is specified the pipeline will run with the Sanger HPC-specific configuration.

3. Once the run has finished successfully and you have inspected the output, clean up intermediate files. The `work/` directory and `.nextflow.log` are useful for troubleshooting — do not delete them until you are satisfied the outputs are correct:

   ```bash
   rm -rf work .nextflow*
   ```

   Alternatively, use `nextflow clean` for more fine-grained control over which runs and intermediate files are removed.

#### Using on the Sanger farm

First load the latest pipeline module:

```bash
module load generate_mags
```

Then run on the command line. For instance, to see a help message:

```bash
generate_mags --help
```

Submit to LSF:

```bash
bsub -o output.o -e error.e -q oversubscribed -R "select[mem>4000] rusage[mem=4000]" -M4000 \
    generate_mags \
        --manifest manifest.csv \
        --outdir my_output
```

:warning: It is strongly recommended to run no more than 100 samples per pipeline invocation to reduce exposure to transient LSF and I/O errors.

### Input

#### Manifest (`--manifest`)

A CSV file with the required header `ID,R1,R2`, containing per-sample paths to paired `.fastq.gz` files:

```
ID,R1,R2
sampleA,/path/to/sampleA_1.fastq.gz,/path/to/sampleA_2.fastq.gz
sampleB,/path/to/sampleB_1.fastq.gz,/path/to/sampleB_2.fastq.gz
```

#### Generating a manifest

**Sanger users:** the [manifest_generator](https://gitlab.internal.sanger.ac.uk/sanger-pathogens/pipelines/manifest_generator/) tool can generate a compatible `ID,R1,R2` manifest from a directory of FASTQ files or from iRODS.

#### Other input modes

This pipeline supports additional input modes via the `mixed_input` sub-workflow — these can be combined in a single run:

- **iRODS** (Sanger internal) — specify `--studyid`, `--runid`, `--laneid`, and/or `--plexid` on the command line; at least `--studyid` or `--runid` is required. A batch CSV of multiple iRODS searches can be supplied via `--manifest_of_lanes`. Requires an active iRODS session (`iinit`).
- **ENA download** — supply a file of ENA accession IDs via `--manifest_ena`. Set `--accession_type` to `run` (default), `sample`, or `study`.
- **Directory scan** — provide a path to a directory of FASTQ files via `--manifest_from_dir`. Use `--fastq_validation` (`strict`/`relaxed`, default: `strict`) and `--max_depth` (default: `0`) to control discovery.

Run `--help` for the full parameter list.

### Output

Results are written to `--outdir` (default: `./results`):

```
results/
  metawrap_qc/
    cleaned_reads/
      <sample_ID>_clean_1.fastq.gz          # Host-removed forward reads
      <sample_ID>_clean_2.fastq.gz          # Host-removed reverse reads
    read_removal_statistics.csv             # Read removal statistics
  host_reads/
    <sample_ID>_host_1.fastq.gz            # Host reads (if --publish_host_reads)
    <sample_ID>_host_2.fastq.gz
  <sample_ID>_saved_raw_assemblies/         # Assembly output (if --keep_assembly)
    <sample_ID>_metaspades_contigs.fasta
    <sample_ID>_megahit_final.contigs.fa
    <sample_ID>_assembly_graph_with_scaffolds.gfa
    <sample_ID>_scaffolds.fasta
  <sample_ID>_saved_raw_bins/               # Binning output (if --keep_binning)
    *_bins/
  <sample_ID>_bin_refinement_outdir/        # Bin refinement output (if --keep_allbins)
    metawrap_50_5_bins/                     # Final consolidated bins (completeness ≥50%, contamination ≤5%)
    concoct_bins/
    maxbin2_bins/
    metabat2_bins/
  <sample_ID>_reassemble_bins_outdir/       # Reassembled bins (if --skip_reassembly false)
    <sample_ID>_*.fa
    <sample_ID>_*.stats
```

### Parameters

**General options**

| Option       | Type   | Default     | Description                                |
| ------------ | ------ | ----------- | ------------------------------------------ |
| `--manifest` | `path` | (required)  | Input manifest CSV with header `ID,R1,R2`. |
| `--outdir`   | `path` | `./results` | Directory where results are written.       |

---

**QC options**

| Option               | Type      | Default | Description                                                              |
| -------------------- | --------- | ------- | ------------------------------------------------------------------------ |
| `--skip_qc`          | `boolean` | `false` | Skip MetaWrap QC (adapter trimming and host read removal).               |
| `--keep_metawrap_qc` | `boolean` | `false` | Retain MetaWrap QC output files (cleaned reads, host reads, statistics). |

---

**Assembly and binning options**

| Option            | Type      | Default | Description                                                  |
| ----------------- | --------- | ------- | ------------------------------------------------------------ |
| `--keep_assembly` | `boolean` | `false` | Retain raw assembly FASTA files.                             |
| `--keep_binning`  | `boolean` | `false` | Retain raw binning output files.                             |
| `--keep_allbins`  | `boolean` | `false` | Retain bin refinement output (all binner outputs and stats). |
| `--fastspades`    | `boolean` | `false` | Use the `--fast` option for SPAdes assembly.                 |

---

**Reassembly options**

| Option              | Type      | Default | Description                         |
| ------------------- | --------- | ------- | ----------------------------------- |
| `--skip_reassembly` | `boolean` | `false` | Skip bin reassembly.                |
| `--keep_reassembly` | `boolean` | `false` | Retain bin reassembly output files. |

---

**Database options**

| Option            | Type     | Default                       | Description                                                                    |
| ----------------- | -------- | ----------------------------- | ------------------------------------------------------------------------------ |
| `--bmtagger_db`   | `path`   | `/data/pam/software/bmtagger` | Path to BMTagger host genome index directory.                                  |
| `--bmtagger_host` | `string` | `T2T-CHM13v2.0`               | Stem of the BMTagger index file names (e.g. for `hg38.srprism.*`, use `hg38`). |

### Advanced usage

#### Skipping reassembly

Bin reassembly is enabled by default. To skip it and save compute time:

```bash
nextflow run main.nf --manifest manifest.csv --skip_reassembly true --outdir my_output
```

#### Keeping intermediate outputs for use with `-resume`

To enable `-resume` after partial runs, retain intermediate outputs:

```bash
nextflow run main.nf \
    --manifest manifest.csv \
    --keep_assembly true \
    --keep_binning true \
    --keep_allbins true \
    --outdir my_output
```

### Dependencies

All software dependencies are containerised within the MetaWRAP custom image. The following databases must be available:

- **BMTagger database** (`--bmtagger_db`, `--bmtagger_host`): required for human read removal. Pre-configured on the Sanger HPC (T2T-CHM13v2.0). For external users, build a BMTagger index for your host genome following the [MetaWRAP database installation guide](https://github.com/bxlab/metaWRAP/blob/master/installation/database_installation.md).
- **CheckM database**: bundled inside the container (Version 2015-01-16; not externally configurable).

**Hardware requirements**: ≥64 GB RAM and ≥8 CPUs are recommended. metaSPAdes in particular is memory-intensive.

## Software versions

| Software                                                            | Version | Image                                                           |
| ------------------------------------------------------------------- | ------- | --------------------------------------------------------------- |
| MetaWRAP (metaSPAdes, MEGAHIT, MetaBat2, MaxBin2, CONCOCT, CheckM1) | 1.3.2   | `quay.io/sangerpathogens/metawrap_custom:1.3.2-phred_locked-c3` |

See `modules/` for pinned container versions.

## Troubleshooting

- **Assembly fails with insufficient memory**: metaSPAdes is memory-intensive. Increase memory allocation via a custom Nextflow config, or use `--fastspades true` for reduced memory usage.
- **BMTagger database not found**: ensure `--bmtagger_db` points to the directory containing the BMTagger index files and `--bmtagger_host` matches the file stem.
- **`-resume` does not restart correctly**: intermediate files may have been deleted by cleanup processes. Use `--keep_*` options to retain files needed for resuming.
- **Resuming a failed run**: add `-resume` to restart from cached intermediate results (only works if relevant intermediate files were kept).
- For further help, check `.nextflow.log` and the per-process `.command.log` logs in the `work/` directory.

Sanger users may find [this page](https://ssg-confluence.internal.sanger.ac.uk/spaces/PaMI/pages/181078206/General+pipeline+info#Generalpipelineinfo-Troubleshootingafailedpipelinerunandsendingabugreport) useful for troubleshooting Nextflow pipeline runs.

## Issues and Contributions

**GitHub users:** if you find an issue with this pipeline, or would like to suggest an improvement, please log an issue or open a pull request on this repository.

**Sanger users:** if you need internal support, you can raise an issue on the PAM Freshservice portal: https://sanger.freshservice.com/support/catalog/items/426
