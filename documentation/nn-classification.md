# <a name="top"></a> `v-annotate.pl` nearest-neighbor based classification mode

* [Overview](#overview)
* [Requirements](#requirements)
* [How It Works](#how-it-works)
* [Model Info File Setup](#minfo-setup)
* [Stockholm Alignment File Format](#stk-format)
* [Checking that the Consensus Sequences Agree](#consensus-check)
* [Classification Region Specification](#region-spec)
* [Output Files](#output)
* [Related Alerts](#alerts)
* [Tutorial Example](#tutorial)

---

## Overview<a name="overview"></a>

VADR's nearest-neighbor based classification mode allows sequences to be classified based on their similarity to reference sequences in a training alignment, rather than solely on the best-scoring model match, which is the default mode. This is particularly useful for viruses with well-defined subtypes or serotypes where classification should be based on genetic similarity within specific genomic regions.

In this mode, after a sequence is aligned to its best-matching model, VADR compares it against all sequences in a reference alignment and assigns the group and subgroup of the sequence with the highest percent identity (the "nearest neighbor"). This classification can optionally be restricted to a specific model region, such as VP1 for enteroviruses.

## Requirements<a name="requirements"></a>

To enable nearest-neighbor based classification, you need:

1. **A Stockholm format classification alignment file** (`.stk`) - The alignment's nongap reference (RF) columns must correspond to the consensus positions of the covariance model (CM), so it must have the same number of nongap RF positions as the model. Typically this is the seed alignment used to build the CM, but it does not have to be (do not use the alignment written by `cmbuild -O` as is: it lacks the `#=GS` group and subgroup annotation, see [below](#consensus-check)). For example, the seed alignment merged with additional full-length sequences aligned to the CM (e.g. with `cmalign` and `esl-alimerge`, keeping the RF annotation unchanged) also qualifies. See [Stockholm Alignment File Format](#stk-format).
2. **Group and subgroup annotations** in the classification alignment file using `#=GS` markup
3. **A modified model info file** (`.minfo`) that references the classification alignment file using special `:FILE:` syntax
4. **(Optional) Region boundaries** specified in the alignment file for region-specific classification

## How It Works<a name="how-it-works"></a>

The classification process follows these steps:

1. **Initial classification**: The sequence is classified to its best-matching model using standard VADR procedures
2. **Alignment**: The sequence is aligned to the model
3. **Nearest-neighbor search**: The aligned sequence is compared to all sequences in the reference alignment
4. **Percent identity calculation**: For each reference sequence, the fractional identity is calculated as the number of identical nucleotides divided by the number of **nongap reference (RF) positions**. **Crucially, gap RF positions (inserts) are completely ignored** - only RF (model) positions are used in the calculation. An ambiguous (`N`) residue, in either the sequence or the reference, is also never counted as an observed position, since it can never match: a stretch of `N`s neither lowers nor raises the identity. If no reference sequence has even one observed position left, no NN call is made (group and subgroup reported as `-`).
5. **Assignment**: The group and subgroup of the reference sequence with the highest percent identity becomes the classification for the input sequence
6. **Second nearest-neighbor**: The reference sequence with the highest identity from a different subgroup is identified to assess classification confidence

If a classification region is specified (e.g., VP1 positions 2467-3393), classification is based only on that region. If the input sequence doesn't sufficiently cover the specified region (default minimum: 40nt), the full sequence is used instead and an alert is reported.

### When is a subgroup reported?<a name="subgroup-reported"></a>

If every reference sequence in a model's classification alignment has a subgroup (`#=GS <seqname> SG`), then every sequence that receives a nearest-neighbor classification receives a subgroup, with two exceptions:

1. **`--nn_altnosub` is used, and the sequence was classified on an alternative region and its top two nearest neighbors are nearly tied.** That is, the sequence has both an `nnalrgcl` alert (too few nucleotides in the classification region, so the full aligned sequence was used) and an `nnindfcl` alert (its identities to its nearest neighbor and to its nearest neighbor from a different subgroup differ by less than `--nn_indefclass`, default 0.05). The group is reported, the subgroup is reported as `-`, and the `nnalrgcl` alert detail ends with `subgroup not reported`. `--nn_altnosub` is off by default. See [Scenario 6](#scenario6).
2. **No reference sequence has any informative position in common with the sequence**, meaning no position at which both have a nucleotide (not a gap or N). No nearest-neighbor call is made, and group and subgroup are both reported as `-`.

So, with `--nn_altnosub`, **not every sequence gets a subgroup (type) classification**: a sequence that does not cover the classification region well enough is classified on an alternative region, and if its two nearest references from different subgroups are nearly equally similar, VADR reports only the group. The subgroup appears as `-` in the `sub grp1` column of the `.sqc` and `.scn` files, and such sequences are counted in a subgroup `-` row of the `.mdl` file. Without `--nn_altnosub` the same sequences get a subgroup, and can be found by having both the `nnalrgcl` and `nnindfcl` alerts.

`--nn_altnosub` uses the `nnindfcl` threshold. To blank the subgroup only for closer ties, lower it, e.g. `--nn_altnosub --nn_indefclass 0.03`; note that this also changes which sequences classified on the classification region get an `nnindfcl` alert.

## Model Info File Setup<a name="minfo-setup"></a>

To enable nearest-neighbor classification, modify your model info (`.minfo`) file to use the `:FILE:` syntax for the `group` and `subgroup` fields:

```
MODEL evB group:":FILE:evB.stk" subgroup:":FILE:evB.stk" cmfile:"evB.cm" length:"7562" blastdb:"evB.vadr.protein.fa"
```

**Key points:**
- Both `group` and `subgroup` must reference the same alignment file
- To classify by group only, use `:FILE:` for `group` and leave `subgroup` out (`v-annotate.pl` does not accept `subgroup` read from a file without `group`)
- The syntax is `:FILE:<filename>` where `<filename>` is the Stockholm alignment file
- The alignment file should be in the same directory as the `.minfo` file or in `$VADRMODELDIR`
- You can disable this feature with `--ignore_nnclass`

**Example `.minfo` file:**
```
MODEL evB group:":FILE:evB.stk" subgroup:":FILE:evB.stk" cmfile:"evB.cm" length:"7562" blastdb:"evB.vadr.protein.fa"
FEATURE evB type:"gene" coords:"742..7398:+" gene:"POLY" product:"polyprotein"
FEATURE evB type:"CDS" coords:"742..7398:+" gene:"POLY" product:"polyprotein"
FEATURE evB type:"mat_peptide" coords:"742..1518:+" gene:"POLY" product:"VP4"
FEATURE evB type:"mat_peptide" coords:"1519..2316:+" gene:"POLY" product:"VP2"
FEATURE evB type:"mat_peptide" coords:"2317..3036:+" gene:"POLY" product:"VP3"
FEATURE evB type:"mat_peptide" coords:"3037..3945:+" gene:"POLY" product:"VP1"
```

## Stockholm Alignment File Format<a name="stk-format"></a>

The classification alignment must be in Stockholm format with specific annotations. Its nongap RF columns must correspond one-to-one to the consensus positions of the covariance model. VADR checks only that the nongap RF length equals the model length, so it is up to you to make sure the columns actually correspond. The simplest way to satisfy this is to use the seed alignment the CM was built from, but that is not required. There are two ways to change the set of reference sequences used for classification:

- **Classification-only change:** point the `:FILE:` fields in the `.minfo` file at a different or expanded alignment, such as the seed alignment merged with additional full-length reference sequences aligned to the CM, with the RF annotation unchanged. The CM is not rebuilt, so feature annotation is unaffected. Only group/subgroup classification, and any alerts that depend on it, can change.
- **Seed+rebuild:** add the new reference sequences to the seed alignment and rebuild the CM from it. This changes the CM as well as the classification alignment, so annotation output can change too.

**Important:** When building your CM with `cmbuild`, use the `--hand` option to preserve the RF annotation:

```bash
cmbuild --noss --hand toy-nn.cm toy-nn.stk
```

The `--hand` option ensures that the RF annotation (which columns are reference vs. insert) from your input alignment is preserved exactly. Without `--hand`, `cmbuild` may modify the RF definition based on conservation patterns.

### Required per-sequence annotations:

Group and subgroup must be specified for each sequence using `#=GS` markup:

```
#=GS <seqname> GP <group>
#=GS <seqname> SG <subgroup>
```

**Example:**
```
# STOCKHOLM 1.0

#=GS AB426608.1 GP EVB
#=GS AB426608.1 SG E30
#=GS HM777023.1 GP EVB
#=GS HM777023.1 SG E18
#=GS KF311743.1 GP EVB
#=GS KF311743.1 SG CV-B5
#=GS MK012537.1 GP EVB
#=GS MK012537.1 SG CV-B3

AB426608.1    TTAAAACAGCCTGTGGGTTGT...
HM777023.1    TTAAAACAGCCTGTGGGTTCT...
KF311743.1    TTAAAACAGCCTGTGGGTTCT...
MK012537.1    TTAAAACAGCCTGTGGGTTGT...
#=GC RF       UUAAAACAGCCUGUGGGUUgU...
//
```

**Key points:**
- `GP` annotations define the group (e.g., "EVB" for Enterovirus B)
- `SG` annotations define the subgroup (e.g., "E30", "CV-B5" for specific serotypes)
- The `#=GC RF` line defines reference (model) positions used for percent identity calculations:
  - Any **non-gap character** (letter, uppercase or lowercase) indicates a nongap RF position used in calculations
  - Any **gap character** (`.` or `-`) indicates an insert column (gap RF position) ignored in calculations
  - Uppercase vs. lowercase letters indicate conservation level (uppercase = more conserved)
  - The nongap letters should be the CM's consensus sequence exactly, as output by `cmemit -c`: RNA (`U`, not `T`), with its uppercase and lowercase letters (see [below](#consensus-check))
- Every sequence must have a `GP` annotation if the model info file reads `group` from the alignment, and an `SG` annotation if it reads `subgroup` from it. With `group` but no `subgroup` read from the alignment (see [Model Info File Setup](#minfo-setup)), only `GP` is needed. `v-annotate.pl` stops with an error at startup if any sequence lacks a needed annotation, since a sequence whose nearest neighbor lacked it would get no group or subgroup. This is checked for every model in the model info file, but not with `--ignore_nnclass`.

## Checking that the Consensus Sequences Agree<a name="consensus-check"></a>

A model built from a classification (seed) alignment has three representations of its consensus sequence, which should agree: the CM's consensus sequence (as output by `cmemit -c`), the model's sequence in the blastn fasta file (`<model key>.fa`), and the nongap letters of the classification alignment's `#=GC RF` annotation. When a CM is built with `cmbuild --hand`, the RF letters only designate which columns are consensus columns: they do not affect any CM parameter, and `cmbuild` does not change them. So if RF letters are edited by hand (for example, to turn insert columns into consensus columns), or are kept from an earlier version of the alignment, the three can disagree without any error being reported. The CM file's annotation lines then record the edited RF letters too, and so do alignments output by `v-annotate.pl` (e.g. with `--out_stk`), which have the RF annotation `cmalign` outputs for the model.

The miniscript `miniscripts/vadr-check-model-consensus.pl` checks this. Run it after editing the RF annotation of a seed or classification alignment, after building or rebuilding a CM with `cmbuild --hand`, and before releasing a model library:

```
perl $VADRSCRIPTSDIR/miniscripts/vadr-check-model-consensus.pl <model dir> <model key>
```

For each model in `<model dir>/<model key>.minfo`, it compares the CM consensus with the model's sequence in `<model key>.fa` and with the RF annotation of the model's classification alignment (the `:FILE:` file), if there is one, and reports each differing position (in model coordinates) as one of:

- a letter difference
- an `x`: RF annotation can mark a consensus column with `x` instead of a letter
- a case-only difference, e.g. `a` instead of `A`
- a `T`/`U` difference

Any difference, including a case-only or `T`/`U` difference, gives exit status 1: the RF annotation and the fasta sequence should be the CM consensus exactly. The script also gives exit status 1 if any sequence of a classification alignment lacks `#=GS` `GP` annotation when the model info file reads `group` from that alignment, or `SG` annotation when it reads `subgroup` from it (a model info file with `group` but no `subgroup` read from the alignment needs only `GP`). The CM consensus is computed from the CM file itself. `cmemit`, `cmsearch` and `cmalign` (and so `v-annotate.pl`) read a CM from its `cmpress` files (`<model key>.cm.i1m` and others) instead when they exist, so a CM file replaced (e.g. with `cp`) without re-running `cmpress` would otherwise be checked as the old model; if the pressed files give a different consensus, the script reports them as out of date and gives exit status 1. Run `cmpress -F <model key>.cm` to update them. Options `-m`, `-i` and `-n` name the CM, model info and fasta files if they are not `<model dir>/<model key>.cm`, `.minfo` and `.fa`, `--stk <f>` also checks alignment `<f>` (for a library with one model), and `--tsv <f>` saves the results in a tab-delimited file.

With `--fix <dir>`, the script writes corrected copies of the fasta file and of each classification alignment that has differences to `<dir>`, using the CM consensus exactly. It never modifies its input files. In a corrected alignment only the letters of the `#=GC RF` lines change; gap columns and all other lines are unchanged. After checking the corrected files and copying them into the model directory:

- rebuild the CM from the corrected alignment with the same `cmbuild` options, so that its annotation lines are updated (its parameters do not change), and run `cmpress` on it
- regenerate the fasta file's BLAST database and index: `makeblastdb -in <model key>.fa -dbtype nucl` and `esl-sfetch --index <model key>.fa`

**Do not use `cmbuild -O` to correct the RF annotation.** With `--hand`, `cmbuild -O` writes the RF annotation of the input alignment out unchanged. Its output alignment also lacks the `#=GS` `GP` and `SG` annotation and the `#=GF VADR-classification-rf-start-pos` and `VADR-classification-rf-stop-pos` lines, so using it as the classification alignment would remove every group and subgroup assignment.

**The same convention applies to every model**, including models built by `v-build.pl` from a single sequence: `<model key>.fa` holds the CM consensus as output by `cmemit -c`. `v-build.pl` writes it that way (see [building a VADR model library](build.md#library)), so its models pass this check. Models built with `v-build.pl` from VADR 1.7.3 or earlier have the reference sequence itself, in uppercase DNA, as `<model key>.fa` and are reported as inconsistent: case and `T`/`U` differences, and possibly letter differences at ambiguous nucleotides (e.g. `N`) in the reference sequence and at base pairs where the reference sequence has a non-canonical pair, which the CM consensus replaces with a canonical one. Such models work with `v-annotate.pl` as before. Models built with `v-build.pl --skipbuild` have no CM, so they cannot be checked; their `<model key>.fa` also holds the reference sequence.

## Classification Region Specification<a name="region-spec"></a>

To restrict classification to a specific model region (recommended for viruses with hypervariable regions):

### Optional alignment file annotations:

```
#=GF VADR-classification-rf-start-pos <start>
#=GF VADR-classification-rf-stop-pos  <stop>
```

**Example (VP1 region for enterovirus B):**
```
# STOCKHOLM 1.0

#=GF VADR-classification-rf-start-pos 2467
#=GF VADR-classification-rf-stop-pos  3393

#=GS AB426608.1 GP EVB
#=GS AB426608.1 SG E30
...
```

**Key points:**
- Positions are 1-based model reference (RF) positions
- If specified, only these positions are used for calculating percent identity
- Sequences with fewer than 40nt (default) in this region will use the full sequence instead (gaps and Ns are not counted)
- You can change the minimum length with `--nn_regionlen <n>`
- You can ignore region specifications with `--ignore_nnregion`

## Output Files<a name="output"></a>

### `.scn` output file

When nearest-neighbor classification is enabled, VADR creates a `.scn` (sequence classification neighbor) output file with detailed classification information for each sequence.

**Example `.scn` output:**
```
#seq  seq         seq                           sub     fract                     sub      fract                  fid  nnregion_seqspan    nnregion  nnregion  seq   
#idx  name        len   p/f   ant  model  grp1  grp1      id1  seq1         grp2  grp2     id2     seq2          diff        mdl_coords  mdl_coords     covrg  alerts
#---  ----------  ----  ----  ---  -----  ----  -----  ------  -----------  ----  -------  ------  ----------  ------  ----------------  ----------  --------  ------
1     KX171337.1  7421  PASS  yes  evB    EVB   EV-B106 1.0000  KX171337.1  EVB   EV-B77   0.7168  AJ493062.2  0.2832  2467..3393:+  2467..3393:+      1.0000  -
2     JF416934.1   976  PASS  yes  evB    EVB   EV-B110 1.0000  JF416934.1  EVB   EV-B112  0.7440  KJ418244.1  0.2560  2467..3393:+  2467..3393:+      1.0000  -
```

**Field descriptions:**

| Field | Description |
|-------|-------------|
| `seq idx` | Index of sequence in input file |
| `seq name` | Sequence name |
| `seq len` | Sequence length |
| `p/f` | PASS or FAIL |
| `ant` | yes if annotated, no if not |
| `model` | Best-matching model name |
| `grp1` | Group of nearest-neighbor sequence |
| `sub grp1` | Subgroup of nearest-neighbor sequence |
| `fract id1` | Fractional identity to nearest neighbor (0-1) |
| `seq1` | Name of nearest-neighbor sequence |
| `grp2` | Group of second nearest-neighbor (different subgroup) |
| `sub grp2` | Subgroup of second nearest-neighbor |
| `fract id2` | Fractional identity to second nearest neighbor |
| `seq2` | Name of second nearest-neighbor sequence |
| `fid diff` | Difference: `fract id1 - fract id2` |
| `nnregion_seqspan mdl_coords` | Model positions sequence actually spans |
| `nnregion mdl_coords` | Model region used for classification |
| `nnregion covrg` | Coverage: sequence span / classification region (positions in the span that are gaps or Ns count as covered; the `nnptrgcl` alert uses a stricter measure, see [Related Alerts](#alerts)) |
| `seq alerts` | Per-sequence alerts for this sequence |

For complete `.scn` format documentation, see [formats.md](formats.md#scn).

### Modified `.mdl` and `.sqc` files

The `.mdl` and `.sqc` files show group/subgroup assignments based on nearest-neighbor classification when enabled.

## Related Alerts<a name="alerts"></a>

VADR reports several alerts specific to nearest-neighbor classification:

| Alert code | Long name | Description | Default fatal? |
|------------|-----------|-------------|----------------|
| `nnindfcl` | INDEFINITE_CLASSIFICATION_NN | Low difference between fractional identity of sequence and its nearest neighbor vs. 2nd nearest neighbor | never |
| `nnloidcl` | LOW_ID_CLASSIFICATION_NN | Low fractional identity of sequence and its nearest neighbor | never |
| `nnalrgcl` | ALT_REGION_CLASSIFICATION_NN | Alternative alignment region used to find nearest neighbor because sequence has too few nucleotides (not gaps or Ns) in specified region | never |
| `nnptrgcl` | PARTIAL_REGION_CLASSIFICATION_NN | Only part of the specified alignment region used to find nearest neighbor because sequence has nucleotides (not gaps or Ns) at too few positions in region: the number of region positions at which the sequence has a nucleotide, divided by the region length, is less than `--nn_partclass` (default 0.5). This fires both when the sequence does not span the whole region and when it spans the region but is mostly Ns or deletions there | never |

`indfclas` (model-based classification) and `nnindfcl` (nearest-neighbor classification) both flag a near-tie between the top two candidates from different subgroups; treat the reported subgroup as uncertain.

### Adjusting alert thresholds:

You can modify alert thresholds with command-line options:

```bash
v-annotate.pl --nn_indefclass 0.10    # fractional difference threshold (default: 0.05)
v-annotate.pl --nn_lowidclass 0.70    # fractional identity threshold (default: 0.75)
v-annotate.pl --nn_partclass 0.40     # fractional region coverage threshold (default: 0.50)
```

**Example:** To require 80% identity to nearest neighbor and 10% difference to second nearest:
```bash
v-annotate.pl --nn_lowidclass 0.80 --nn_indefclass 0.10 myseqs.fa output-dir
```

## Tutorial Example<a name="tutorial"></a>

This tutorial demonstrates nearest-neighbor classification using a minimal toy example with 3 enterovirus-like sequences.

### Step 1: Create the reference alignment

Create a file `toy-nn.stk` with three reference sequences from different serotypes (this file is in `documentation/nn-files/toy-nn.stk`):

```stockholm
# STOCKHOLM 1.0

#=GF VADR-classification-rf-start-pos 7
#=GF VADR-classification-rf-stop-pos  18

#=GS refseq_E30 GP EVB
#=GS refseq_E30 SG E30
#=GS refseq_E18 GP EVB
#=GS refseq_E18 SG E18
#=GS refseq_CVB5 GP EVB
#=GS refseq_CVB5 SG CV-B5

refseq_E30    AAAAACGGGGCCCCCTTTTTAAAA..GGGGGGGG
refseq_E18    AAAAACGGGGTTTTTTTTTTAAAA..GGGGGGGG
refseq_CVB5   AAAAACGGGGAAAAATTTTTAAAAaaGGGGGGGG
#=GC RF       AAAAACGGGGuuuuuUUUUUAAAA..GGGGGGGG
//
```

**Explanation:**
- Three reference sequences representing E30, E18, and CV-B5 serotypes
- Classification region: RF positions 7-18 (the middle variable region)
- `#=GC RF` line shows reference positions:
  - **Any character (uppercase or lowercase letter)** = nongap RF (model) position that **is used** for percent identity calculation
  - **Uppercase letters** = more highly conserved nongap RF positions
  - **Lowercase letters** = less well conserved nongap RF positions
  - **Gaps (periods or dashes)** = insert columns (gap RF positions) that **are ignored** for percent identity calculation
  - The nongap RF letters are the consensus sequence (`cmemit -c`) of the CM built from this alignment in Step 2
- Insert columns appear at alignment positions 25-26 (`..`, `..`, `aa` in sequences, `..` in RF)
- All three sequences share identical nongap RF nucleotides in flanking regions
- They differ in the classification region (nongap RF positions 7-18)

### Step 2: Build the covariance model

Build the covariance model (CM) from the seed alignment using `cmbuild` (this CM file is in documentation/nn-files/toy-nn.cm):

```bash
cmbuild --noss --hand toy-nn.cm toy-nn.stk
```

**Explanation:**
- `--noss`: Do not use secondary structure information (our toy example has none)
- `--hand`: **Critical option** - Preserve the RF annotation from the input alignment. Without this option, `cmbuild` may modify which columns are reference vs. insert columns. This option ensures the RF annotation you defined is maintained exactly in the model.
- `toy-nn.cm`: Output CM file
- `toy-nn.stk`: Input seed alignment (this same file will be referenced in the model info file)

**Important**: The input alignment file `toy-nn.stk` already contains all required annotations (`#=GS` for group/subgroup, `#=GF` for classification region, and `#=GC RF` for reference positions). This same file will be used by VADR for nearest-neighbor classification.

### Step 3: Create the model info file

Create `toy-nn.minfo` (this file is in documentation/nn-files/toy-nn.minfo):

```
MODEL toy-nn group:":FILE:toy-nn.stk" subgroup:":FILE:toy-nn.stk" cmfile:"toy-nn.cm" length:"32"
FEATURE toy-nn type:"gene" coords:"1..32:+" gene:"TEST"
```

**Explanation:**
- The `:FILE:toy-nn.stk` syntax tells VADR to use nearest-neighbor classification
- Both `group` and `subgroup` reference the same seed alignment file (the one with `#=GS` and `#=GF` annotations)
- The alignment file must have the same RF structure as the CM built from it

### Step 4: Create test sequences

Create `test-nn.fa` with sequences to classify (this file is in documentation/nn-files/test-nn.fa):

```fasta
>seq1_should_be_E30
AAAAAACGGGGCCCCCTTTTTAAAAGGGGGGGG
>seq2_should_be_E18
AAAAAACGGGGTTTTTTTTTTAAAAGGGGGGGG
>seq3_closest_to_CVB5
AAAAAACGGGGAAAAGTTTTTAAAAGGGGGGGG
>seq4_different_inserts
AAAAAACGGGGCCCCCTTTTTAAAATTGGGGGGGG
>seq5_partial_region
AAAAAACGGGGNNNNNNNNNNAAAAGGGGGGGG
```

**Explanation:**
- `seq1`: Identical to refseq_E30 in all RF positions → should classify as E30
- `seq2`: Identical to refseq_E18 in all RF positions → should classify as E18
- `seq3`: One mismatch from refseq_CVB5 in classification region (G vs A at RF position 12) → should classify as CV-B5
- `seq4`: Identical to refseq_E30 in RF positions but has different inserts (TT at insert positions 25-26) - inserts are ignored so should classify as E30 with 100% identity
- `seq5`: Has Ns in classification region → too few observed nucleotides in the region, so the full sequence is used (`nnalrgcl` alert)

### Step 5: Run `v-annotate.pl`

```bash
v-annotate.pl -f --out_stk \
  --mdir $VADRSCRIPTSDIR/documentation/nn-files \
  --mkey toy-nn \
  $VADRSCRIPTSDIR/documentation/nn-files/test-nn.fa \
  va-nn
```

**Explanation of options:**
- `-f`: Force overwrite of output directory if it exists
- `--out_stk`: Output the alignment of input sequences to the model in Stockholm format (creates `va-nn/va-nn.vadr.toy-nn.align.stk`)
- `--mdir $VADRSCRIPTSDIR/documentation/nn-files`: Directory containing model files (`toy-nn.cm`, `toy-nn.stk`, `toy-nn.minfo`)
- `--mkey toy-nn`: Use model files with prefix `toy-nn` instead of default `vadr`
- `$VADRSCRIPTSDIR/documentation/nn-files/test-nn.fa`: Input sequences to classify
- `va-nn`: Output directory to create

**Note on classification region length**: Our classification region (RF positions 7-18) is 12 nucleotides long, which is less than the default minimum of 40 nucleotides. However, `v-annotate.pl` automatically lowers the minimum to half the region length, rounded up (6 here), when that is less than 40nt, so no additional options are needed.

### Step 6: Examine the alignment and .scn output

Look at `va-nn/va-nn.vadr.scn`:
```
# STOCKHOLM 1.0
#=GF AU Infernal 1.1.5

seq1_should_be_E30             AAAAACGGG..GCCCCCTTTTTAAAA..GGGGGGGG
#=GR seq1_should_be_E30     PP *********..***************..********
seq2_should_be_E18             AAAAACGGG..GTTTTTTTTTTAAAA..GGGGGGGG
#=GR seq2_should_be_E18     PP *********..***************..********
seq3_closest_to_CVB5           AAAAACGGG..GAAAAGTTTTTAAAA..GGGGGGGG
#=GR seq3_closest_to_CVB5   PP *********..***************..********
seq4_different_inserts         AAAAACGGGggGCCCCCTTTTTAAAAttGGGGGGGG
#=GR seq4_different_inserts PP ******87511678899*******************
seq5_partial_region            AAAAACGGG..GNNNNNNNNNNAAAA..GGGGGGGG
#=GR seq5_partial_region    PP *********..***************..********
#=GC SS_cons                   :::::::::..:::::::::::::::..::::::::
#=GC RF                        AAAAACGGG..GtttttTTTTTAAAA..GGGGGGGG
#=GC RFCOLX.                   000000000..111111111122222..22222333
#=GC RFCOL.X                   123456789..012345678901234..56789012
//
```

And look at `va-nn/va-nn.vadr.scn`:

```
#seq  seq                     seq                           sub     fract                     sub    fract                 fid  nnregion_seqspan    nnregion  nnregion  seq   
#idx  name                    len  p/f   ant  model   grp1  grp1      id1  seq1         grp2  grp2     id2  seq2          diff        mdl_coords  mdl_coords     covrg  alerts
#---  ----------------------  ---  ----  ---  ------  ----  -----  ------  -----------  ----  ----  ------  ----------  ------  ----------------  ----------  --------  ------
1     seq1_should_be_E30       32  PASS  yes  toy-nn  EVB   E30    1.0000  refseq_E30   EVB   E18   0.5833  refseq_E18  0.4167           7..18:+     7..18:+    1.0000  -     
2     seq2_should_be_E18       32  PASS  yes  toy-nn  EVB   E18    1.0000  refseq_E18   EVB   E30   0.5833  refseq_E30  0.4167           7..18:+     7..18:+    1.0000  -     
3     seq3_closest_to_CVB5     32  PASS  yes  toy-nn  EVB   CV-B5  0.9167  refseq_CVB5  EVB   E30   0.5833  refseq_E30  0.3334           7..18:+     7..18:+    1.0000  -     
4     seq4_different_inserts   36  PASS  yes  toy-nn  EVB   E30    1.0000  refseq_E30   EVB   E18   0.5833  refseq_E18  0.4167           7..18:+     7..18:+    1.0000  -     
5     seq5_partial_region      32  PASS  yes  toy-nn  EVB   E30    1.0000  refseq_E30   EVB   E18   1.0000  refseq_E18  0.0000           1..32:+     1..32:+    1.0000  INDEFINITE_CLASSIFICATION_NN(nnindfcl),ALT_REGION_CLASSIFICATION_NN(nnalrgcl)
```

**Interpretation:**
- `seq1`: 100% identity (12/12 RF positions) to refseq_E30 in classification region → classified as E30
- `seq2`: 100% identity (12/12 RF positions) to refseq_E18 → classified as E18  
- `seq3`: 91.67% (11/12) identity to refseq_CVB5 (one mismatch at RF position 12) → classified as CV-B5
- `seq4`: **100% identity to refseq_E30 despite different inserts** (gg at insert positions after RF position 9) - demonstrates that insert columns are completely ignored in identity calculation
- `seq5`: The classification region has fewer observed nucleotides (not N, not gap) than the minimum (6, half the 12-nt region length, because that is less than the `--nn_regionlen` default of 40), so the full sequence is used (`nnalrgcl`); outside the N-masked region, `seq5` matches both E30 and E18 at every remaining (non-N) position, so both get a perfect 1.0000 identity and the near-tie triggers `nnindfcl`. Ns are never counted as observed positions, so they neither lower the identity nor trigger `nnloidcl` on their own.

### Step 7: Understanding the results

**Key observations:**

1. **Fractional identity (`fract id1`)**: Calculated only over non-gap reference positions in the classification region (would have been full sequence if region not used)

2. **Region coverage (`nnregion covrg`)**: Shows what fraction of the classification region the sequence actually spans
   - Value of 1.0 = sequence fully spans the classification region
   - Value < 1.0 = partial coverage (may trigger alerts)
   - Ns and deletions inside the span count as covered in this column, but not for the `nnptrgcl` alert, which counts only positions where the sequence has a nucleotide (see Scenario 4)

3. **Second nearest neighbor (`seq2`)**: Always from a different subgroup, used to assess classification confidence
   - Large difference (`fid diff`) = confident classification
   - Small difference = ambiguous classification (may trigger `nnindfcl` alert)

4. **Classification coordinates**: 
   - `nnregion_seqspan mdl_coords` shows which model positions the sequence actually covers
   - `nnregion mdl_coords` shows the full classification region defined in the alignment

### Common scenarios and alerts:

**Scenario 1: High confidence classification**
```
fract id1: 0.95, fract id2: 0.70, fid diff: 0.25
```
→ Clear classification, no alerts

**Scenario 2: Low identity to nearest neighbor**
```
fract id1: 0.68, threshold: 0.75
```
→ `nnloidcl` alert: sequence may be a novel serotype or contamination

**Scenario 3: Ambiguous classification**
```
fract id1: 0.85, fract id2: 0.83, fid diff: 0.02, threshold: 0.05
```
→ `nnindfcl` alert: sequence may be recombinant or misclassified

**Scenario 4: Few nucleotides in the classification region**
```
nnregion_seqspan mdl_coords: 61..140:+, nnregion mdl_coords: 61..140:+, nnregion covrg: 1.0000
alert detail: 25 of 80 positions in region 61..140:+ are nucleotides (0.312<0.500); sequence spans 61..140:+
```
→ `nnptrgcl` alert: the sequence has a nucleotide (not a gap or N) at fewer than half of the classification region's positions, so the classification rests on a small part of the region. This happens when the sequence does not span the whole region, or (as here) spans it but is mostly Ns or deletions in it. The fractional identity is computed only over positions with nucleotides, so it can be high even though it is based on few positions. If fewer than `--nn_regionlen` (default 40) positions have nucleotides, the region is not used at all (Scenario 5).

**Scenario 5: Classification region not used**
```
nnregion_seqspan mdl_coords: 1..32:+, nnregion mdl_coords: 1..32:+ (full sequence used instead of 7..18, which has fewer than the minimum number of nucleotides)
alert detail: region used 1..32:+ != 7..18:+
```
→ `nnalrgcl` alert: used alternative region for classification

**Scenario 6: Alternative region and a near-tie** <a name="scenario6"></a>

The classification region (61..140) is all Ns, so the full sequence is used (`nnalrgcl`), and outside the region the sequence is equally similar to `ref_A` (subgroup A) and `ref_B` (subgroup B) (`nnindfcl`). Default output (`sub grp1` is `A`, chosen only because `ref_A` comes first in the classification alignment):
```
#idx  name                  len  p/f   ant  model       grp1  grp1     id1  seq1   grp2  grp2     id2  seq2     diff        mdl_coords  mdl_coords     covrg  alerts
1     seq1_altregion_tie    200  FAIL  yes  toy-nnmask  TOY   A     1.0000  ref_A  TOY   B     1.0000  ref_B  0.0000          1..200:+    1..200:+    1.0000  INDEFINITE_CLASSIFICATION_NN(nnindfcl),ALT_REGION_CLASSIFICATION_NN(nnalrgcl),LOW_COVERAGE(lowcovrg)
```
With `--nn_altnosub` (`sub grp1` is `-`; the `.alt` detail of `nnalrgcl` is `region used 1..200:+ != 61..140:+; subgroup not reported`):
```
#idx  name                  len  p/f   ant  model       grp1  grp1     id1  seq1   grp2  grp2     id2  seq2     diff        mdl_coords  mdl_coords     covrg  alerts
1     seq1_altregion_tie    200  FAIL  yes  toy-nnmask  TOY   -     1.0000  ref_A  TOY   B     1.0000  ref_B  0.0000          1..200:+    1..200:+    1.0000  INDEFINITE_CLASSIFICATION_NN(nnindfcl),ALT_REGION_CLASSIFICATION_NN(nnalrgcl),LOW_COVERAGE(lowcovrg)
```
→ the subgroup of such a call is unreliable. The rest of the sequence often does not distinguish subgroups the way the classification region does. On a set of enterovirus and rhinovirus sequences with known types, among sequences classified on an alternative region whose top-two identity difference was below 0.03, only about one third had been assigned their known type. PASS/FAIL is the same with and without `--nn_altnosub`. See [When is a subgroup reported?](#subgroup-reported).

---

## Additional Options

### Disabling nearest-neighbor classification:

```bash
v-annotate.pl --ignore_nnclass test-seqs.fa output-dir
```
This disables nearest-neighbor classification even if `:FILE:` syntax is present in the `.minfo` file.

### Ignoring classification region specifications:

```bash
v-annotate.pl --ignore_nnregion test-seqs.fa output-dir
```
This uses the full sequence for classification even if region boundaries are specified.

### Not reporting unreliable subgroups:

```bash
v-annotate.pl --nn_altnosub test-seqs.fa output-dir
```
Reports subgroup `-` (group still reported) for sequences classified on an alternative region (`nnalrgcl`) whose top two nearest neighbors are nearly tied (`nnindfcl`). Off by default. See [When is a subgroup reported?](#subgroup-reported).

### Changing minimum region length:

```bash
v-annotate.pl --nn_regionlen 60 test-seqs.fa output-dir
```
Sets minimum subsequence length for region-based classification to 60nt. By default, if a classification region is specified in the alignment file, the minimum is 40nt, or half the region length (rounded up) if that is less than 40nt. This option replaces 40 with `<n>`; the half-region-length limit still applies. Gaps and Ns are not counted toward the minimum.

---

## Tips and Best Practices

1. **Choose classification regions carefully**: Select regions with high variability between subtypes but conservation within subtypes (e.g., VP1 for enteroviruses)

2. **Include representative sequences**: Your reference alignment should include at least one sequence from each subgroup you want to detect

3. **Monitor alert thresholds**: Adjust `--nn_lowidclass` and `--nn_indefclass` based on your data:
   - More divergent virus families: lower thresholds (0.70-0.75)
   - Closely related strains: higher thresholds (0.85-0.90)

4. **Check classification confidence**: Always review sequences with:
   - Low `fract id1` values (< 0.75)
   - Small `fid diff` values (< 0.05)
   - `nnptrgcl` alerts (a nucleotide at fewer than half of the classification region's positions) and `nnalrgcl` alerts (classification region not used)

5. **Validate with full-length sequences**: Test your classification system with complete genomes before applying to partial sequences

6. **Update reference alignments**: Periodically add newly characterized sequences to improve classification accuracy

---

## References and Additional Information

- Complete output format descriptions: [formats.md](formats.md)
- Alert descriptions and thresholds: [annotate.md](annotate.md#alerts)
- Model building instructions: [build.md](build.md)
- VADR main documentation: [README.md](README.md)

---

[Back to top](#top)
