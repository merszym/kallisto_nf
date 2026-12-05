# Sedimentary mtDNA Kallisto Pipeline

Many sedaDNA libraries are not suitable for reconstructing (e.g hominin) mtDNA consensus sequences, because they contain too few mtDNA fragments or the data comes from multiple populations in the same layer. Kallisto (Bray et al. 2016) is a kmer-based method that can be used to estimate the affinity of a set of DNA sequences to a provided mtDNA reference panel. 

This pipeline presents a simple workflow for faunal composition data analysis of sedimentary ancient DNA using Kallisto.

This pipeline sits on top of the quicksand pipeline and uses as input the `1-extractedReads` folder of the mammalian family under study

 
## Requirements

- singularity
- nextflow v22.10 (or larger)

## Usage

```
NXF_VER=24.04.4 nextflow run merszym/kallisto_nf --split INPUT-DIR -profile PROFILE
```

INPUT-DIR is a directory (e.g. the `1-extractedReads` folder with family-level binned sequences provided by quicksand) containing unmapped BAM- or FASTQ-files.

**Flags**
```
--trim           N       Trim N bases on each end of DNA reads before running kallisto (default: 3)
--maxlen         N       Remove reads longer than N from the BAM-files (default: 50)
--kallisto_mask  N       Mask any assignment lower than N 'est_counts' from the kallisto-plot (default: 25). Decrease for low coverage data
--outdir         STRING  Custom name for output directory
```

### Example Output 

The pipeline produces a heat-map showing the relative mtDNA abundance estimates for the sequences in each BAM file. 

(TO BE DONE)


## Profiles

(TO BE DONE)

## Creation of Kallisto and Bowtie2 indice
First check, that the labels and the genomes match!

```
bash check_profile.sh assets/FAMILY/
```

If no errors pop up, create the databases:

```
singularity exec https://depot.galaxyproject.org/singularity/kallisto:0.44.0--h7d86c95_2 kallisto index -k 21 -i GROUP_k21.idx GENOMES.fa
cd bowtie_index/
bowtie2-build ../genomes.fasta GROUP
```
