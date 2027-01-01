# VADR 1.x release notes 

## Contents

- [1.8 (December 2026)](#vadr-18-release-december-2026)
  - [Highlights](#highlights) · [Compatibility: read before upgrading](#compatibility-read-before-upgrading) · [Changes in default output](#changes-in-default-output) · [`v-annotate.pl`: new options and output files](#v-annotatepl-new-options-and-output-files) · [`v-annotate.pl`: other behavior changes](#v-annotatepl-other-behavior-changes) · [`v-annotate.pl`: bug fixes](#v-annotatepl-bug-fixes) · [`v-scan.pl`](#v-scanpl) · [`v-build.pl`](#v-buildpl) · [Model libraries installed by `vadr-install.sh`](#model-libraries-installed-by-vadr-installsh) · [other scripts and documentation](#other-scripts-and-documentation)
- [1.7.3 (September 2026)](#vadr-173-release-september-2026)
- [1.7.2 (September 2026): Hotfix](#vadr-172-release-september-2026-hotfix)
- [1.7.1 (September 2026)](#vadr-171-release-september-2026)
- [1.7 (September 2025): Major update](#vadr-17-release-september-2025-major-update)
- [1.6.4 (June 2024): Bug fix](#vadr-164-release-june-2024-bug-fix-release)
- [1.6.3 (December 2023): (very) Minor update](#vadr-163-release-december-2023-very-minor-update)
- [1.6.2 (December 2023): Bug fix](#vadr-162-release-december-2023-bug-fix-release)
- [1.6.1 (November 2023): (very) Minor update](#vadr-161-release-november-2023-very-minor-update)
- [1.6 (November 2023): Major update](#vadr-16-release-november-2023-major-update)
- [1.5.1 (February 2023): Bug fix](#vadr-151-release-february-2023-bug-fix-release)
- [1.5 (September 2022): Major update](#vadr-15-release-september-2022-major-update)
- [1.4.2 (July 2022): Minor update](#vadr-142-release-july-2022-minor-update)
- [1.4.1 (January 2022): Bug fix](#vadr-141-release-january-2022-bug-fix-release)
- [1.4 (December 2021): Major update](#vadr-14-release-december-2021-major-update)
- [1.3 (July 2021): Major update](#vadr-13-release-july-2021-major-update)
- [1.2.1 (June 2021): Bug fix update](#vadr-121-release-june-2021-bug-fix-update)
- [1.2 (April 2021): Major update](#vadr-12-release-april-2021-major-update)
- [1.1.3 (February 2021): Minor update](#vadr-113-release-february-2021-minor-update)
- [1.1.2 (November 2020): Minor update](#vadr-112-release-november-2020-minor-update)
- [1.1.1 (July 2020): Minor update](#vadr-111-release-july-2020-minor-update)
- [1.1 (May 2020): Major update](#vadr-11-release-may-2020-major-update)
- [1.0.6 (April 2020): Bug fix](#vadr-106-release-april-2020-bug-fix-release)
- [1.0.5 (March 2020): Minor update](#vadr-105-release-march-2020-minor-update)
- [1.0.4 (March 2020): Bug fix](#vadr-104-release-march-2020-bug-fix-release)
- [1.0.3 (March 2020): Minor update](#vadr-103-release-march-2020-minor-update)
- [1.0.2 (January 2020): Bug fix](#vadr-102-release-january-2020-bug-fix-release)
- [1.0.1 (December 2019): Minor update](#vadr-101-release-december-2019-minor-update)
- [1.0 (November 2019): First major](#vadr-10-release-november-2019-first-major-release)


### Unreleased changes (draft)
  * **Compatibility: read before upgrading**
    - `v-annotate.pl`, `v-scan.pl` and `v-build.pl` now stop with an
      error at startup if a model name or an output directory name
      contains anything other than letters, digits, `.`, `_` and `-`
      (plus `/` in output directory paths). Such names were pasted
      unquoted into shell commands, so for example a model named
      `X|true` made `v-annotate.pl` run `true` as a command. No model
      in the VADR model libraries is affected (PR #165).
    - `v-annotate.pl`: a 5' or 3' end low similarity region that
      overlaps a feature now also gets a fatal `lowsim5s`/`lowsim3s`
      for any part of it outside the features it overlaps that is at
      least `--lowsim5seq`/`--lowsim3seq` long (15 by default) and
      not within a `lowsim_exc` exception. Previously
      a 1-nt overlap with a CDS was enough to report only the
      non-fatal `lowsim5c`/`lowsim3c`, so a few sequences that
      passed now fail (PR #166).
  * `v-annotate.pl`: bug fixes
    - `-r`: Ns in a 5' or 3' end region that extends past the start or
      end of the best-matching sequence (e.g. a short `--r_file`
      sequence) are now replaced up to that sequence's start or end.
      In 1.8 and earlier the whole region was skipped and its Ns left
      in, which could cause `indf3gap`, `unexleng` and `peptrans`
      failures for N runs over a stop codon. All replacements still
      come from the single best-matching sequence (github issue #160;
      PR #162).
    - the best model's own hit on the opposite strand could be
      reported as the second-best model (`.sqc` `model2`, `scdiff`
      and `diffpnt`, and the `indfclas` alert) for models with no
      subgroup, including models with nearest-neighbor
      classification. In a multi-model library this could also hide
      the real second-best model (github issue #161; PR #163).
  * `v-scan.pl`: `--l_mdl`, `--l_all` and `--l_lib` showed
    `:FILE:<file>` as the group and subgroup of a model that reads
    them from an alignment file (e.g. zika: `:FILE:zika.stk`). They
    now show `[from <file>]`, with a note under the table (PR #164).
  * sequip (installed by `vadr-install.sh`): every shell command it
    builds (`cat`, `rm`, `md5sum`, `makeblastdb`, `esl-translate`,
    `esl-reformat`, `esl-alimerge`) now quotes file and executable
    paths that contain shell metacharacters, and files it reads are
    opened with 3-argument `open()`. Commands for ordinary paths are
    unchanged (sequip PR #3).
  * documentation: the 1.8 release notes' entry for PR #109 now says
    that tied nucleotide hits (not `blastx` hits) are listed in a
    fixed order.

---
### VADR 1.8 release (December 2026)

#### Highlights

- Before upgrading: `v-annotate.pl` now refuses version 1.7-1 or 1.7-2 of the `flavi` model library (use 1.7-3), and model libraries with malformed `alternative_ftr_set_subn` values or with classification alignments missing `GP`/`SG` annotation. See [Compatibility](#compatibility-read-before-upgrading).
- `vadr-install.sh` now installs nine model libraries by default: the new `ebola` library (six ebolavirus species), the `mpxv` library with one model per clade, and an updated `corona` library. See [Model libraries](#model-libraries-installed-by-vadr-installsh).
- New `--ncf` option controls whether alerts for non-coding features (such as `stem_loop` and `ncRNA`) can make a sequence FAIL. See [new options](#v-annotatepl-new-options-and-output-files).
- `blastx` protein validation now considers all alignments and chooses hits per CDS in a new way, which can change protein-validation alerts and PASS/FAIL for models with more than 20 proteins. See [Changes in default output](#changes-in-default-output).
- Output format changes: three new `.alc` columns, a new `.fcd` file, `.ftr` protein coordinates always given as sequence coordinates, and a new `annotated_frame:` field in frameshift alert details. See [Changes in default output](#changes-in-default-output).
- Since VADR 1.4, a CDS truncated at its 5' end could PASS with a `codon_start` whose reading frame has internal stop codons; this release checks that frame, so such sequences can now FAIL. See [other behavior changes](#v-annotatepl-other-behavior-changes).
- Overlapping `blastn` hits are now counted once, so `.sqc` coverage no longer exceeds 1.0. See [Changes in default output](#changes-in-default-output).
- `v-scan.pl -m` writes combined output files for all libraries and rescans unmatched sequences with HMM-based classification; `vadr.config` now uses `--ncf drop` for several libraries. See [`v-scan.pl`](#v-scanpl).
- Many bug fixes, including a crash of `--split` with `--out_allfasta` or `--keep` on models with feature types such as `5'UTR`. See [bug fixes](#v-annotatepl-bug-fixes).
#### Compatibility: read before upgrading

- `v-annotate.pl` now stops with an error at startup if a model
  info (`.minfo`) file gives a `mat_peptide` a parent feature that
  is not a `CDS`. Every model in the `.minfo` file is checked, not
  only the ones a run uses. The HCV models in versions 1.7-1 and
  1.7-2 of the `flavi` model library have this problem, so this
  release refuses those two versions for all sequences, including
  dengue and other non-HCV sequences. Use `flavi` version 1.7-3,
  which corrects it and which `vadr-install.sh` now installs (see
  below); existing installs with 1.7-1 or 1.7-2 must update to
  1.7-3. `flavi` version 1.2-1 is accepted (PR #141).
- `v-annotate.pl` now stops with an error at startup if a model
  info file reads `group` (`subgroup`) from a classification
  alignment (`:FILE:`) in which any sequence has no `#=GS` `GP`
  (`SG`) annotation. Previously a sequence whose nearest neighbor
  lacked the annotation silently got no group (subgroup). Every
  model in the `.minfo` file is checked, unless `--ignore_nnclass`
  is used. A model library with such an alignment must add the
  missing annotation (or, if only groups are wanted, stop reading
  `subgroup` from the alignment) before it can be used with this
  release (PR #156).
- `v-annotate.pl` now stops with an error at startup if a model
  info file has an `alternative_ftr_set_subn` value that is not of
  the form `<set>.<n>` or a feature index (for example, one that
  contains whitespace). Such values were previously used as is,
  silently changing which feature of an alternative feature set
  was annotated. `--ignore_afsetsubn` skips the check (github
  issue #88; PR #151). Libraries with such values must be updated
  to use this release.
- `v-annotate.pl` now stops with an error at startup if a model's
  sequence in the `blastn` database fasta file (`<key>.fa`, or the
  file given with `-n`) does not have the model's length. Seed
  (`-s`), N-replacement (`-r`), `--glsearch` and `--minimap2`
  coordinates are positions in that sequence, so a wrong file
  previously gave wrong model coordinates without an error. All
  model libraries that `vadr-install.sh` installs pass the check
  (PR #150).
- the `mpxv` model library that `vadr-install.sh` now installs
  (1.7-2) has no protein HMM files, so `v-annotate.pl --pv_hmmer`
  cannot be used with it (see the model libraries section below).
- model info files that use the new `insertn_mdl_exc`,
  `deletin_mdl_exc` or `indfstr_mdl_exc` exception keys (see below)
  require this release or later: earlier versions of `v-annotate.pl`
  stop with an "invalid exception key" error. The existing
  `insertn_exc`, `deletin_exc` and `indfstr_exc` keys are still
  accepted and keep their meaning (PR #126).
- on negative strand CDSs, an `insertn_exc` or `deletin_exc` value
  now applies at the same model position to both the nucleotide-
  and protein-based alert (`insertnn`/`insertnp`,
  `deletinn`/`deletinp`), the position shown in either alert's
  `mdl coords` field. Previously the two alerts looked up different
  positions for the same insertion or deletion. Positive strand
  behavior is unchanged. A model with such exceptions on a negative
  strand CDS may need its values checked (PR #109).
- for models built with this version of `v-build.pl`, the
  `.vadr.fa` file (the sequence that goes into a library's
  `<key>.fa` file) is the CM consensus sequence as output by
  `cmemit -c`, in RNA with uppercase and lowercase letters, not the
  GenBank sequence. The GenBank sequence, exactly as fetched, is now
  in the new `.vadr.ref.fa` file, which no VADR program reads.
  Scripts that expect `<key>.fa` to hold the reference sequence in
  uppercase DNA may need updating. Libraries built with earlier
  versions are unaffected until rebuilt (see `v-build.pl` below;
  PR #152).
- several output files change format (see below); scripts that
  parse them may need updating, in particular for the new `.alc`
  columns, the new `annotated_frame:N;` field in frameshift alert
  details, and the new `noannotn` alert details.

#### Changes in default output

(details in the entries below)

- `.alc`: three new columns, and the `yes*` value is no longer used
  (PR #130)
- `v-scan.pl`: non-coding feature alerts no longer cause FAIL for
  the `hcv`, `zika`, `flavi` and `corona` libraries (`vadr.config`
  now uses `--ncf drop` for them; see `v-scan.pl` below)
- new `.fcd` output file, written by every run; `.ftr` `p_from`
  and `p_to` are now always sequence coordinates (PR #122)
- `blastx` now reports all alignments by default (`-num_alignments`
  is the number of proteins in the model's blastx database, not
  20), and `blastx` hits are chosen per CDS in a new way; for
  models with more than 20 proteins, protein-validation alerts and
  PASS/FAIL can change (PRs #111, #119 and #120)
- protein-validation alerts (`indfantp`, `indfstrp`, `cdsstopp`,
  `insertnp`, `deletinp`) report exact model coordinates (PR #125)
- corrected sequence coordinates for `blastx`-based alerts on
  negative strand CDSs, and for `insertnp` on both strands (PR #109)
- `codon_start` for some 5'-truncated CDSs, an internal stop
  codon check that now always runs, and a new `annotated_frame:N;`
  field in every frameshift alert's details (PR #140)
- `cause:`/`restore:`/`intermediate:` text of some frameshift
  alerts on multi-segment (spliced or ribosomal slippage) CDSs
  (PRs #142 and #143)
- coordinates, and in rare cases confidence (high vs low) or
  presence, of frameshift alerts whose region begins at or crosses
  a segment boundary of a CDS with an intron or other gap between
  segments; such coordinates can now have more than one segment
  (PR #146)
- feature tables no longer contain the children (e.g.
  `mat_peptide`s) of a CDS that is output as a `misc_feature`
  (PR #114)
- the `noannotn` alert details say which of three causes applied
  (PR #112)
- nearest-neighbor (group/subgroup) classification: a region with
  too few observed nucleotides falls back to the full sequence;
  with `-r`, replaced positions are not counted; `:FILE:` values
  are no longer reported as a group/subgroup (PRs #115, #135 and
  #136); `nnptrgcl` also fires when the region is mostly Ns or
  deletions, with new description and detail text (PR #154)
- overlapping hits are counted once in `.sqc` coverage and, with
  `-s` or `-r`, in `blastn` scores, which can add a `lowcovrg` alert
  (PR #108)
- `.dcr` `did swap` field is `yes` only if the swap was performed
  (PR #116)
- `v-scan.pl -m`: new combined output files, and sequences that
  match no library by `blastn` are rescanned with HMM-based
  classification (PRs #117 and #129)

#### `v-annotate.pl`: new options and output files

- new `--nn_altnosub` option: in nearest-neighbor (group/subgroup)
  classification, a sequence classified on an alternative region
  (`nnalrgcl` alert, too few nucleotides in the classification
  region) whose top two nearest neighbors are nearly tied
  (`nnindfcl` alert) is reported with its group but subgroup `-`,
  and "subgroup not reported" is added to the `nnalrgcl` detail.
  Off by default; default output is unchanged. With the option,
  not every sequence receives a subgroup. The documentation now
  says exactly when a nearest-neighbor classification has no
  subgroup, and that `indfclas` and `nnindfcl` both mean the
  reported subgroup is uncertain. See
  [`nn-classification.md`](documentation/nn-classification.md#subgroup-reported)
  (PR #154).
- new `--ncf <s>` option sets the policy for non-coding feature
  (ncf) type features (`stem_loop`, `ncRNA`, `regulatory`,
  `primer_bind`, `misc_feature`, `repeat_region` and
  `misc_structure`) that have alerts that are normally fatal. The
  default, `--ncf fail`, is unchanged from previous versions. With
  `--ncf drop`, an ncf type feature never affects whether a
  sequence passes or fails; the sequence passes or fails exactly as
  it would if its model had no ncf type features. GenBank uses
  `misc_feature` only for CDS with errors and drops features of
  these types that have errors, instead of converting them to
  `misc_feature`s or annotating them with notes; GenBank runs
  `v-annotate.pl` with `--ncf drop`. (`misc_structure` is not an
  INSDC feature type; it is written to the feature tables
  unchanged.) With `--ncf drop`:
  - alerts for ncf type features are non-fatal (reported in `.alt`
    and `.ftr` but not in `.alt.list` or `.fail.tbl` notes);
  - an alert that would be fatal for another feature type causes
    the feature to be dropped from both `.pass.tbl` and
    `.fail.tbl`;
  - a completely deleted ncf type feature gets the non-fatal
    `deletina` alert instead of the fatal `deletins` alert;
  - a low similarity region that overlaps an ncf type feature is
    reported as `lowsim5s`/`lowsim3s`/`lowsimis` (using the
    sequence-level thresholds) unless it also overlaps another
    feature; the ncf type feature gets its (non-fatal)
    feature-level low similarity alert and is dropped.

  For model libraries with ncf type features (e.g. `sarscov2`,
  `corona`, `flavi`, `zika`), some sequences
  that fail only because of alerts in such features pass with
  `--ncf drop`, and sequences with a low similarity region inside
  such a feature may fail with a sequence-level `lowsim*s` alert if
  the region reaches the sequence-level length threshold. See
  [`annotate.md`](documentation/annotate.md#ncf) (PR #124).
- new `.minfo` FEATURE key `ncf_always_fail:"1"` opts an ncf type
  feature out of `--ncf drop`: its alerts cause failure as with
  `--ncf fail`. It has no effect with `--ncf fail`. It is an error
  for any other feature type, or together with
  `misc_not_failure:"1"` on the same feature (PR #124).
- with `--ncf drop`, `misc_not_failure:"1"` on an ncf type feature
  is an error unless the new legacy option `--mnf_legacy` is also
  used (or `--ignore_mnf`). With `--mnf_legacy`, such a feature is
  still dropped if it has an alert that would otherwise be fatal,
  but it absorbs an overlapping low similarity region shorter than
  `--lowsim5lftr`, `--lowsim3lftr` or `--lowsimilftr` (default 30),
  so that no sequence-level alert is reported for it, as with
  `--ncf fail`. The `sarscov2` and `corona` models have
  `misc_not_failure:"1"` on the `s2m` `stem_loop` and need
  `--mnf_legacy` with `--ncf drop`. `misc_not_failure` on ncf type
  features is not recommended for new models. See
  [`annotate.md`](documentation/annotate.md#ncf-mnf-legacy) (PR #124).
- new `--ncf misc` policy, for runs not intended for GenBank
  submission: every ncf type feature is treated as if it had
  `misc_not_failure:"1"`. An alert that can be made non-fatal by
  `misc_not_failure` does not fail the sequence; instead the
  feature is output as a `misc_feature` with a `similar to X` note
  (X is the feature's product or gene, or its type if it has
  neither). Other fatal alerts still fail the sequence. As with
  `--ncf drop`, a low similarity region that overlaps an ncf type
  feature is also judged at the sequence level as if the feature
  were not annotated, and a completely deleted ncf type feature
  gets the non-fatal `deletina` alert. A feature with
  `misc_not_failure:"1"` in the model info file still absorbs
  overlapping low similarity regions and does not count towards
  the `nmiscftr` threshold, as with `--ncf fail`, so `--ncf misc`
  never fails a sequence that `--ncf fail` passes because of it.
  `ncf_always_fail:"1"` opts a feature out, as with `--ncf drop`;
  `--mnf_legacy` cannot be used with `--ncf misc`. See
  [`annotate.md`](documentation/annotate.md#ncf) (PR #148).
- new `.minfo` exception keys `insertn_mdl_exc`, `deletin_mdl_exc`
  and `indfstr_mdl_exc`: the recommended alternatives to the
  existing `insertn_exc`, `deletin_exc` and `indfstr_exc` keys, for
  the `insertnp`/`insertnn`, `deletinp`/`deletinn` and
  `indfstrp`/`indfstrn` alerts respectively. The new keys' values
  are exact model positions, as shown in an alert's `mdl coords`
  field (see the exact protein-validation alert coordinates
  below). The existing keys are retained for existing models and,
  for the protein-validation alerts `insertnp`/`deletinp`/
  `indfstrp` only, still match on the approximate,
  protein-position-derived position used by VADR 1.7.3 and
  earlier (the nucleotide-based alerts `insertnn`/`deletinn`/
  `indfstrn` always matched, and still match, on the exact
  position, under either key name). A feature (or `MODEL` line,
  for `indfstr_exc`/`indfstr_mdl_exc`) that defines both the
  existing and the new key for the same alert is a `v-annotate.pl`
  error. See the
  [exceptions section of `annotate.md`](documentation/annotate.md#exceptionsmdl)
  for when to use which key. Using these keys requires this release
  (see Compatibility above; PR #126).
- new `--out_idl` option creates a per-indel tabular output file
  (`.idl`) with one line for each insertion and deletion in a CDS
  longer than the default maximum length, whether or not an
  exception exempts it, with its approximate and exact model
  positions and the maximum length that applied. The format is
  described [here](documentation/formats.md#idl) (PR #134).
- new `.fcd` output file, written by every run, with one line per
  annotated CDS recording the protein-validation hit that was
  selected for it: the query type (full sequence or predicted CDS),
  the library protein, its raw score, the number of tied proteins,
  and the hit's sequence and model coordinates. With `--pv_hmmer`
  it is written from the HMMER hits; with `--pv_skip` it has only a
  header. The format is described [here](documentation/formats.md#fcd).
  Also, the `.ftr` `p_from` and `p_to` fields were sequence
  coordinates when the selected `blastx` hit was to the full
  sequence but positions in the predicted CDS when it was to the
  CDS; they are now always sequence coordinates (PR #122).
- new `--mm2_z <n>` option sets minimap2's z-drop for `--minimap2`
  seeding, default 10000 (minimap2's `-x asm20` default is 200).
  With the default of 200, minimap2 split alignments at large
  indels into records that VADR discarded. Only `--minimap2` runs
  are affected (`mpxv` in the standard `v-scan.pl` configuration);
  they are faster, with few alert differences (PR #107).

#### `v-annotate.pl`: other behavior changes

- `.alc` output file format change: three columns are added after
  `num seqs`, before the long description. `non-fatal` is `all`
  for alerts that do not cause failure; for alerts that do, it is
  `-` if every instance is fatal, or the reasons for the non-fatal
  instances (`drop` for non-coding features dropped with
  `--ncf drop`, `mnf` for `misc_not_failure` features), e.g.
  `drop:15,mnf:2`. `seqs fail` is the number of sequences with at
  least one fatal instance of the alert, and `seqs alone` the
  number of sequences for which it is the only fatal alert code.
  The `causes failure` column is now always `yes` or `no`: the
  `yes*` value, which meant that `misc_not_failure` could make the
  alert non-fatal for at least one feature in the model library,
  is no longer used. The `.alc` file format is described
  [here](documentation/formats.md#alc) (PR #130).
- `blastx` `-num_alignments` now defaults to the number of
  proteins in the model's blastx database, so every protein with a
  hit is reported (previously the `--xnumali` default was 20).
  `--xnumali <n>` still sets it. For models with more than 20
  proteins in their blastx database, the protein that belongs to a
  CDS could be left out, giving a spurious fatal `indfantn` alert.
  With all alignments reported, alignments of the full sequence
  that the limit used to hide could cause other false alerts, so
  `blastx` hits are now chosen per CDS: up to four candidates (the
  highest-scoring and longest alignment of either query, and of the
  predicted CDS alone) compete in the existing fewest-fatal-alerts
  choice, and an alignment of the full sequence is used for a CDS
  only if it is on the CDS's strand and in the expected location.
  For models with 20 or fewer proteins (most current model
  libraries), output is unchanged by the new default. For models
  with many proteins, protein-validation alerts and PASS/FAIL can
  change, mostly from FAIL to PASS, and `blastx` takes longer
  (e.g. 2-3x overall for `cox1` and `cytb`). For a model with an
  average of at least two proteins per CDS, each predicted CDS is
  now searched only against its own feature's proteins, which gives
  the same output and is much faster on large protein libraries
  (about 16x for protein validation with an HIV-1 model of about
  3,000 proteins) (PRs #111, #119 and #120).
- the `indfantp`, `indfstrp`, `cdsstopp`, `insertnp` and
  `deletinp` protein-validation alerts now report exact,
  alignment-derived model coordinates, instead of approximate,
  protein-position-derived coordinates; the `mdl coords` field of
  an alert of one of these types in the `.alt` output file can now
  always be read directly as a model position. Model coordinates
  are now also reported where they used to be `-`, for
  `indfantp`/`indfstrp` with `--pv_hmmer` and for hits to library
  proteins longer than the reference CDS (PR #125).
- `codon_start` for a 5'-truncated CDS whose first nucleotides are
  aligned in a different frame from most of the CDS is now the
  frame of most of the CDS (the dominant frame), unless a
  `mat_peptide` start or stop lies in that first region. The
  `cdsstopn`/`mutendex`/`mutendns` internal stop check now always
  runs, in the `codon_start` frame; it used to be skipped for such
  CDSs, so a CDS could pass with internal stops in its
  `codon_start` frame. Every frameshift alert's details now end
  with `annotated_frame:N;`, the frame reported as `codon_start`.
  On recent GenBank samples, about 0.6% of sequences changed,
  almost all of which already failed. (github issue #139; PR #140)
- fixes which indels frameshift alerts (`fsthicft`, `fsthicfi`,
  `fstlocft`, `fstlocfi`, `fstukcft`, `fstukcfi`) report as
  `cause:`, `restore:` and `intermediate:` on multi-segment CDSs:
  indels at the start of a segment other than the first are now
  reported, a deletion at a segment boundary is reported only if it
  changes the frame, and a deletion spanning a segment boundary
  (e.g. a ribosomal slippage position) is reported as one deletion.
  Previously `cause:` could be blank (with a Perl "uninitialized
  value" warning) or name the wrong indel. Alert codes,
  coordinates and PASS/FAIL are unchanged (PRs #142 and #143).
- a frameshift alert's region in a CDS with more than one segment
  (e.g. a spliced CDS) now includes only positions in the CDS's
  segments. Previously, a region that began at or crossed a segment
  boundary included the sequence and model positions between the
  segments (e.g. an intron), which counted toward its length
  (`--fstminnti`, `--fstminntt`), its `shifted_avgpp` (and so high
  vs low confidence) and its `fst_exc` exemption check, and were
  reported in its coordinates: for HIV-1 tat/rev, spans of 2-3 kb
  for shifts of tens of nucleotides. Such a region is now reported
  with one coordinate segment per CDS segment it overlaps. CDSs
  whose segments overlap or are adjacent (e.g. ribosomal slippage)
  are unchanged. In 21,599 HIV-1 genomes, 200 of 5,743 frameshift
  alerts changed coordinates, one changed from high to low
  confidence, and no sequence changed PASS/FAIL. See
  [`alerts.md`](documentation/alerts.md#example-frameshift) (PR #146).
- a feature whose parent CDS is output as a `misc_feature` is now
  left out of the feature table, instead of being output with a
  `protein_id` that matches no CDS (a side effect of the 1.7.1
  change that lets only CDS features become `misc_feature`s).
  `protein_id` values are numbered as before 1.7.1. Submitter notes
  are unchanged. None of GenBank's current model and option
  configurations produce such features (PR #114).
- the `noannotn` (NO_ANNOTATION) alert's details, previously always
  `[-]`, now say which of its three causes applied: no match in the
  classification stage, a match in the `-r` N-replacement
  pre-screen but not in classification, or a match in
  classification but not in coverage determination (PR #112).
- nearest-neighbor (group/subgroup) classification now uses the
  classification region only if it contains at least
  `--nn_regionlen` observed nucleotides (not gaps, not Ns, not `-r`
  replaced positions), in every run. Previously, without `-r`,
  alignment columns were counted, so a region that was all N or
  mostly gap was classified on almost nothing; now the full
  sequence is used and an `nnalrgcl` alert is reported, and that
  alert's long description says the sequence has too few
  nucleotides in the specified region. If half the classification
  region length (rounded up) is less than `--nn_regionlen`, that is
  the minimum (previously the region length). Only group/subgroup
  values and the non-fatal `nn*cl` alerts can change, and only in
  models with a nearest-neighbor classification alignment;
  PASS/FAIL and feature tables are unchanged (PR #136).
- with `-r`, positions in which Ns were replaced no longer count
  toward nearest-neighbor (group/subgroup) classification, because
  they come from a sequence in the `-r` blastn DB and biased the
  classification toward it. Only group/subgroup values and the
  non-fatal `nn*cl` alerts can change, and only for sequences with
  Ns in models with a nearest-neighbor classification alignment;
  PASS/FAIL and feature tables are unchanged. See
  [`annotate.md`](documentation/annotate.md#options-replace)
  (PR #135).
- the `nnptrgcl` (PARTIAL_REGION_CLASSIFICATION_NN) alert's
  coverage is now the fraction of the classification region's
  positions at which the sequence has a nucleotide (not a gap, not
  an N, not a `-r` replaced position), instead of the fraction of
  the region the sequence spans. It now also fires when a sequence
  spans the region but is mostly Ns or deletions in it, so a
  classification based on few nucleotides is still flagged now that
  Ns no longer lower the identity (see the bug fix below). Its long
  description and detail text changed (e.g. `363 of 927 positions
  in region 2389..3315:+ are nucleotides (0.392<0.500); sequence
  spans 2515..2877:+`), and the
  `--nn_partclass` help now calls it a coverage threshold. For a
  sequence with no Ns or deletions in the region, the alert is
  unchanged. Only this non-fatal alert can change; PASS/FAIL,
  group/subgroup values and feature tables are unchanged. The
  `nnalrgcl` (ALT_REGION_CLASSIFICATION_NN) long description now
  also says "(not gaps or Ns)", matching how it has been computed
  since PR #136 (PR #154).
- for a model that uses nearest-neighbor classification
  (`:FILE:` group and subgroup values in the `.minfo` file),
  sequences that are not classified by nearest neighbor (e.g.
  reverse complemented sequences, or all sequences with
  `--ignore_nnclass`) are now reported with group and subgroup `-`
  instead of the `:FILE:` value, and are counted in a `-` row of
  the `.mdl` file (PR #115).
- overlapping hits are now counted once in sequence and model
  coverage (`.sqc`), which could exceed 1.0 and hide a `lowcovrg`
  alert; and, with `-s` or `-r`, in `blastn` classification scores,
  using the best-scoring hit at each position, so that a more
  divergent model with more fragmented hits no longer outscores a
  closer one. Overlapping hits are most common with `-s`. `.sqc`
  scores and coverage can drop, and a sequence whose true coverage
  is below the `lowcovrg` threshold now gets a `lowcovrg` alert
  (PR #108).
- the `.dcr` file's `did swap` field is now `yes` only if the
  swap was performed; it used to be `yes` whenever the swap was
  proposed, including swaps that an earlier doctoring of the same
  sequence prevented (PR #116).
- with `--split`, `--wait` is now real elapsed time (the default
  of 500 minutes previously lasted about 200 hours; PR #110).

#### `v-annotate.pl`: bug fixes

- fixes a fatal error (`vdr_CoordsSegmentCreate, stop is invalid`)
  during protein validation of a negative strand CDS with a
  `blastx` insertion near its 5' end, and wrong sequence
  coordinates of `insertnp`, `deletinp`, `indf5pst`, `indf3pst`
  and `indfstrp` alerts, mostly on negative strand CDSs; `insertnn`
  on a negative strand CDS now reports the model position after
  which the insertion occurs in the CDS direction, as `insertnp`
  does. Nucleotide hits with tied coordinates (e.g. in `discontn`
  alert details) are now listed in a fixed order (PR #109).
- fixes an alignment doctoring crash (`failed to account for all
  nucleotides`) when the residue closest to a gapped start or stop
  codon position is in an insert column; doctoring is now declined
  in that case, as with `--nodcr` (github issue #106; PR #116)
- fixes a crash (`unable to parse frame_stok`) on a CDS segment
  whose nucleotides all align as inserts, seen with long runs of
  Ns in coding regions (github issue #137; PR #138)
- fixes a `--glsearch` crash (`does not begin with The best
  scores`) on queries at least 1.33 times as long as the model
  (github issue #127; PR #128)
- fixes `--split --origfa`, which deleted the input file when the
  input ended up in a single chunk (github issue #132; PR #131)
- fixes a crash (`cat ... failed`) with `--split` and
  `--out_allfasta` (or `--keep`) on models with a feature type that
  contains a `'`, such as the `5'UTR` and `3'UTR` features of the
  HCV models in the `flavi` model library. Per-feature output file
  names no longer contain characters outside `[A-Za-z0-9._-]`, so
  they are e.g. `...5UTR.1.fa` instead of `...5'UTR.1.fa`; feature
  types inside output files are unchanged (PR #159)
- fixes nearest-neighbor (group/subgroup) classification's second-best
  match: an operator precedence bug could let a reference of the same
  subgroup as the best match become the reported second-best match,
  which could suppress a legitimate `nnindfcl` alert (PR #154)
- fixes a crash (`model and sequence MSAs have different lengths`)
  classifying a model library with two or more models that each use
  `:FILE:` nearest-neighbor classification in the same `--mdir`; the
  `--keep`-only `.<model>.model.stk` output file is now named per
  model (previously a single, unnamespaced `.model.stk` file was
  overwritten by each model in turn, so only the last model's own
  classification worked) (PR #154)
- nearest-neighbor (group/subgroup) classification's identity
  calculation no longer counts an ambiguous (`N`) residue as an
  observed/informative position, in either sequence or reference;
  an `N` can never match, so counting it inflated the denominator
  and could report a misleadingly low identity (previously as low
  as 0.0000) and a spurious `LOW_ID_CLASSIFICATION_NN` (`nnloidcl`)
  alert for a sequence whose only difference from its nearest
  neighbor was Ns. If no reference sequence has even one
  informative position left, no NN call is made (group/subgroup
  `-`) instead of an arbitrary tied winner (PR #154)
- with `--split`, a run in which a chunk fails now exits with an
  error within about two minutes, naming the failed chunk and quoting
  its error, and stops the other workers; previously the run could
  wait for many hours. `--split --wait <n>` without `-p`, which
  failed on every input, now works (PR #110).
- fixes `-s` with alignment output (`--out_stk`, `--out_afa`,
  `--out_rpstk`, `--out_rpafa`, `--keep` or `--draw_r2dt`), which
  could fail in `esl-alimerge` ("All alignments must have identical
  #=GC RF annotation") when any sequence had an end aligned with
  `cmalign`. This happened with CMs built with `cmbuild --hand` whose
  RF annotation differs from the consensus sequence, and with some
  CMs without basepairs, including 68 `flu` models and two `calici`
  (norovirus) models. Annotation was not affected. With `-s`,
  output alignments now always have the RF annotation `cmalign`
  outputs for the model; for those `flu` and `calici` models, `-s`
  alignments that were output before now differ only in the case
  of some RF characters (github issue #93; PR #149).

#### `v-scan.pl`

- `vadr.config` now gives `--ncf drop` (see `v-annotate.pl` new
  options) for the `hcv`, `zika`, `flavi`, `calici`, `corona`,
  `rsv`, `mpxv` and `ebola` libraries, and `--mnf_legacy` too for
  `corona`, so alerts for non-coding features such as `stem_loop`
  and `ncRNA` no longer make a sequence FAIL with those libraries.
  This matches how GenBank processes these viruses. The `sarscov2`,
  `dengue`, `norovirus` and `flu` lines are unchanged (default
  `--ncf fail`), matching GenBank's submission processing for those
  viruses. For `calici`, `rsv`, `mpxv` and `ebola`, whose models
  have no non-coding features, results do not change. The `mpxv`
  line no longer uses `--xnumali 20`: with the new `blastx` hit
  selection it made no PASS/FAIL difference.
- `vadr.config` has new lines for 21 additional model libraries
  that `vadr-install.sh` does not install; `v-scan.pl` skips those
  lines with a warning unless a library has been downloaded into
  `$VADRINSTALLDIR/vadr-models-<lib>/`.
- with `-m`, new output files combine all libraries and list every
  input sequence in input order: `.vadr.slb` (a per-sequence table
  of library, model, group, subgroup and `PASS`/`FAIL`/`NO-MATCH`),
  `.vadr.alt.list`, `.vadr.pass.tbl`, `.vadr.fail.tbl`,
  `.vadr.pass.list`, `.vadr.fail.list`, `.vadr.pass.fa` and
  `.vadr.fail.fa`. A sequence that matched no library, which
  previously could be missing from every output file, is
  `NO-MATCH` in `.slb` and fails with a `NO_ANNOTATION` alert in
  the other combined files. When exactly one library matched, such
  a sequence is no longer annotated with that library. See
  [`scan.md`](documentation/scan.md#combined) (PR #117).
- with `-m`, sequences that match no library in the `blastn`-based
  classification stage are rescanned with HMM-based classification
  against each library that has a CM file, so short fragments of
  variable regions can be assigned to a library. Sequences that
  already matched are not rescanned. New options `--noclsfb` turns
  the rescan off and `--clsfb_minbit <x>` (default 20) sets its
  minimum bit score. A library with a CM file but without its
  `cmpress` index files is now an error. See
  [`scan.md`](documentation/scan.md#clsfb) (PR #129).
- `v-scan.pl -m --cpu <n>` on a small input no longer fails on the
  second library (github issue #132; PR #131)

#### `v-build.pl`

- the BLAST nucleotide database fasta file `.vadr.fa` now holds the
  CM consensus sequence as output by `cmemit -c` (RNA, uppercase
  and lowercase), named after the model, so that a model's `.fa`
  sequence, CM consensus and classification alignment `#=GC RF`
  annotation can all agree exactly. It differs from the reference
  sequence in case, `U` for `T`, positions that are ambiguous
  nucleotides in the reference and, for models built with a
  structure (`--stk`), positions in non-canonical base pairs. The
  file and its BLAST database are now created after `cmbuild`.
  Previously the file held the reference sequence in uppercase DNA.
  With `--skipbuild` (no CM) it still does.
- new output file `.vadr.ref.fa`: the reference sequence exactly as
  fetched (or as given with `--infa`), as a record of what the model
  was built from. No VADR program reads it. Previously the fetched
  file was overwritten.
- `v-annotate.pl` changes for such `<key>.fa` files, with no effect
  on existing libraries: with `-r`, `U` in the model sequence is
  treated as `T` when replacing Ns and when counting matching
  nucleotides; with `-s --glsearch`, output alignments
  (`--out_stk`, `--keep`, etc.) no longer fail with "All alignments
  must have identical #=GC RF annotation".
- the `--skipbuild` help no longer says that the BLAST nucleotide
  database is not created (it always was) (PR #152)

#### Model libraries installed by `vadr-install.sh`

- new `ebola` library, version 1.7-3: six ebolavirus models (Zaire,
  Sudan, Bundibugyo, Tai Forest, Reston and Bombali). It is
  installed by default, so `vadr-install.sh` now installs nine
  libraries (`--models` can leave it out). `v-annotate.pl` needs
  about 22 GB of RAM per CPU with these models. `vadr.config` has a
  new `ebola` line for `v-scan.pl` (`--split --cpu 1 -r --nomisc
  --ncf drop`).
- `mpxv` 1.4.2-1 -> 1.7-2: four models, one per clade (Ia, Ib, IIa
  and IIb; 1.4.2-1 had only the clade IIb model `NC_063383`), with
  group `MPXV` and the clade as subgroup. 1.7-2 has no protein HMM
  files, so `--pv_hmmer` is not supported with it. Its recommended
  `v-annotate.pl` options changed; the `mpxv` line of `vadr.config`
  now uses them (`--r_lowsimxl 5000 --s_overhang 1000 --lowsim5seq
  30 --lowsim3seq 30` replace `--r_lowsimxl 2000 --s_overhang
  150`). It requires VADR 1.7 or later.
- `corona` 1.3-3 -> 1.6.3-1.
- `flavi` 1.7-2 -> 1.7-3. 1.7-3 fixes the parent of every HCV
  `mat_peptide` and has no other changes; this release of
  `v-annotate.pl` refuses 1.7-1 and 1.7-2 (PR #144)
- the other library versions are unchanged: `calici` 1.7-2, `zika`
  1.7.1-2, `sarscov2` 1.6.3-1, `flu` 1.7-2 and `rsv` 1.7-1.

#### other scripts and documentation

- `vadr-install.sh` downloads VADR from `github.com/NLM-DIR/vadr`
  (previously from `github.com/ncbi/vadr`, which redirects there),
  and the link to the installation documentation it prints at the
  end now works (it used the version number, which is not a git
  tag)
- `v-build.pl`: fixes `--cmnoh3pri`, which failed with "Unknown
  option" (PR #118)
- `miniscripts/annotate-tbl2gff.pl`: removes an undocumented `-f`
  option binding that caused an internal error
- new miniscript `miniscripts/vadr-propose-indel-exc.pl` proposes
  `insertn_mdl_exc`/`deletin_mdl_exc` values from `v-annotate.pl`
  output on trusted sequences: `convert` re-derives legacy
  `insertn_exc`/`deletin_exc` values at exact model positions (from
  `--out_idl` output), `extend` adds values for the `insertnp`/
  `deletinp` alerts reported for trusted sequences, and `compare`
  lists PASS/FAIL changes between two runs, for checking the
  held-out folds written with `--cv`. See the
  [exceptions section of `annotate.md`](documentation/annotate.md#exceptionspropose)
  (PR #134).
- new miniscript `miniscripts/vadr-check-model-consensus.pl` checks
  that each model's CM consensus sequence, its sequence in the
  model library's fasta file and the `#=GC RF` annotation of its
  classification alignment agree. They can disagree without any
  error when RF letters are edited for a CM built with
  `cmbuild --hand`. The RF annotation and fasta sequence must be the
  CM consensus exactly, including case and `U` (not `T`); any
  difference gives exit status 1, as does a classification
  alignment sequence without the `#=GS` `GP`/`SG` annotation the
  model info file needs. The CM consensus is computed from the CM
  file itself, not from its `cmpress` files, which are reported
  if they are out of date. Models built by `v-build.pl`
  from this release pass it (see the `v-build.pl` entry above). `--fix <dir>` writes corrected
  copies of the fasta file and alignments. See
  [`nn-classification.md`](documentation/nn-classification.md#consensus-check).
  The same section notes that `cmbuild -O` output lacks the
  `#=GS` group and subgroup annotation that classification needs.
  The RF annotation in the nearest-neighbor classification
  documentation examples, and of its tutorial alignment
  (`documentation/nn-files/toy-nn.stk`), is now the CM consensus
  (PRs #155 and #158).
- `README.md` has a new top section with a logo, links and example
  output (PRs #121 and #123); GitHub links in the documentation now
  point to `NLM-DIR/vadr`; documentation fixes, including the
  `misc_not_failure` option description and the nearest-neighbor
  classification alignment requirements
- the `--fstminntt` and `--fstminnti` help text and their
  `annotate.md` descriptions now say what the code does: `<n>` is
  the minimum length of a region in an unexpected frame that
  triggers a frameshift alert (a region of length `<n>` is
  reported). They previously described `<n>` as the maximum length
  allowed without an alert, which was off by one. Behavior is
  unchanged (PR #153)

---
### VADR 1.7.3 release (September 2026)
  * `v-annotate.pl` behavior is unchanged in this release; annotation
    results are identical to 1.7.2 (only the version string in output
    files differs). Everything below affects `vadr-install.sh` and
    `v-scan.pl` only.
  * `vadr-install.sh`:
    - adds `-h`/`--help` and a real, order-free command-line argument
      parser (previously arguments had to appear in a fixed order)
    - adds `--models <s>`, a comma-separated list of model libraries to
      download, for users who only need one or a few (e.g. only
      `calici`); `--list-models` reports every available model library
      along with its download size
    - a failed download now stops the install immediately and names the
      URL that failed; previously a 404 was not caught until a later
      step, where it surfaced as a confusing "corrupt archive" error
    - adds `--dry-run`, which prints what would be downloaded without
      downloading it
  * `v-scan.pl` now skips any model library configured in `vadr.config`
    but not actually installed, instead of dying, so a partial install
    (for example, an install with only the `calici` library) works with
    `v-scan.pl` out of the box
  * `v-scan.pl` behavior change, on an install where a single model
    library backs more than one option key (for example, an install
    containing only the `flavi` library, which backs the `dengue`,
    `hcv` and `flavi` keys; or only `calici`, which backs `norovirus`
    and `calici`): `v-scan.pl` previously skipped its classification
    stage and ran `v-annotate.pl` once per key on the entire input. It
    now classifies first and annotates each sequence only with the key
    it matches, exactly as it already did on a full install.
    Consequences: (1) runs are faster; (2) each key's results now cover
    only its own sequences, where previously every key reported on
    every sequence, including spurious `INCORRECT_SPECIFIED_GROUP`
    failures; (3) **mixed input (for example, dengue and HCV sequences
    together) now stops with the "-m not used but found matches to
    multiple libraries" error on such installs unless `-m` is given**,
    as it already did on a full install; previously it silently
    produced multiple overlapping result sets. Installs where each
    library backs exactly one key (e.g. `rsv` only), and full installs,
    are unchanged.

---
### VADR 1.7.2 release (September 2026): Hotfix
  * a user reported that `vadr-install.sh` was pinning outdated model
    packages for four libraries. Nothing was broken by this: every
    pinned tarball still downloaded and worked, but a fresh install
    got older models than were actually available. This release only
    bumps those four pins:
    - `calici`: `1.2-1` -> `1.7-2`
    - `sarscov2`: `1.3-2` -> `1.6.3-1`
    - `flu`: `1.6.3-2` -> `1.7-2`
    - `rsv`: `1.5-2` -> `1.7-1`
  * no other code changes

---
### VADR 1.7.1 release (September 2026)
  * adds `--draw_r2dt` option to `v-annotate.pl` for drawing secondary
    structure diagrams of classified sequences using
    [R2DT](https://r2dt.bio/); `vadr-install.sh` now installs R2DT
    alongside VADR, pinned to R2DT release `v2.3`
  * adds two new documentation pages: `documentation/r2dt-drawing.md`
    and `documentation/r2dt-templates.md`
  * backward compatibility warning for model package maintainers: a
    `.minfo` file containing `R2DT_TEMPLATE` lines cannot be parsed by
    VADR 1.7 or earlier; the entire model package becomes unusable with
    an older VADR, not just the drawing feature. `R2DT_TEMPLATE` is
    first accepted by VADR 1.7.1. If you maintain a model package whose
    users may still be on an older VADR, keep the `R2DT_TEMPLATE` lines
    in a separate copy of the `.minfo` file (with users who want drawing
    pointing at it via `--mdir`), or ship a version of the package with
    those lines stripped for older-VADR users. See
    `documentation/r2dt-drawing.md#compat` for details.
  * adds the `zika` model library to the set installed by
    `vadr-install.sh`; the Zika models include `R2DT_TEMPLATE` lines and so
    require this release or later. The package also ships the two R2DT
    templates those lines name, and `vadr-install.sh` installs them into
    `$R2DT_DIR/data/local_data/`, so `--draw_r2dt` works for Zika with no
    manual template installation
  * updates the flavi model library to version `1.7-2`, which adds the
    `flavi-no-zika.mlist` model list for use with `--mlist`
  * `v-scan.pl`: adds a `zika` entry to `vadr.config` and restricts the
    generic `flavi` entry with `--mlist flavi-no-zika.mlist`, so Zika
    sequences are annotated with the zika models rather than with the two
    Zika models the flavi library also contains
  * the `r2dt-vadr-env.sh` site-configuration file written by
    `vadr-install.sh` now expresses its paths relative to `$R2DT_DIR`
    instead of absolute paths fixed at install time, so a VADR
    installation can be moved without editing it
  * updates dependencies installed with VADR:
    - Bio-Easel version 0.18
  * `--draw_r2dt` output: a `<out_root>.rdt` summary table (one row per
    sequence/template pair), diagrams in `<out_root>.r2dt-svg/`, and a
    `r2dt_status` column with values `pass` / `skipped` / `fail-nocov` /
    `fail-noaln` / `fail-r2dt`; there is no `.r2dt.warn` file
  * `v-annotate.pl`: only `CDS` features can now become `misc_feature`s;
    previously any feature type except `gene`, `5'UTR`, `3'UTR` and
    `operon` could. GenBank uses `misc_feature` only for CDS with errors.

---
### VADR 1.7 release (September 2025): Major update
  * introduces `v-scan.pl` script for autodetection of
    appropriate model library and annotation using that library
    for each input sequence
  * adds sars-cov-2, flu, rsv, corona, and mpxv model libraries
    to default set that is downloaded by install script
  * adds `--cls_only` option to `v-annotate.pl` for quickly
    classifying best model per sequence and then exiting
  * adds support for `force_first_posn` and `force_final_posn`
    keys in `modelinfo` files for 5' and 3' UTR features
  * adds `--3rules` option to `miniscripts/fasta-trim-terminal-ambigs.pl`
    to mimic how GenBank trims ambiguous nucleotides
    from sequence ends
  * adds `miniscripts/annotate-tbl2gff.pl` script
  * fixes several bugs (github issues #83 and #84)
  * updates dependencies installed with VADR:
    - blast+ version 2.17.0
    - Bio-Easel version 0.17
    - Minimap version 2.30
  
---
### VADR 1.6.4 release (June 2024): Bug fix release
  * no code changes (results should be identical to 1.6.3)
  * removes unnecessary file
    `testfiles/github-issues/iss70-cdsstopn3p/.#1.ntlist` that was
    accidentally included in versions 1.6 to 1.6.3, and which
    causes a problem for the bioconda recipe (github issue #78)
  * adds `use Mozilla::CA` to `v-build.pl` to help with issue on Mac
    OS/X (github issue #80) and adds note about requirement of this
    module to documentation on installation

---
### VADR 1.6.3 release (December 2023): (very) Minor update
  * adds `--forcegene` and `--forcequal` options to `v-annotate.pl`
    for controlling feature table output of qualifiers
  * adds `function` and `gene_syn` qualifiers to feature table output 

---
### VADR 1.6.2 release (December 2023): Bug fix release
  * fixes a problem with installing VADR on silicon Macs with M1/M2
    chips
  * removes separate installation of the HMMER package, scripts use
    copies of HMMER executables installed with Infernal instead

---
### VADR 1.6.1 release (November 2023): (very) Minor update
  * changes *extrant{5,3}* alerts (EXTRA_SEQUENCE_{START,END}) from 
    fatal to non-fatal by default, and default minimum length
    threshold to trigger alerts from 5 down to 1.
  * adds support for `extrant5_exc` and `extrant3_exc` exceptions in
    model info files.

---

### VADR 1.6 release (November 2023): Major update
  * adds new *extrant{5,3}* alerts (EXTRA_SEQUENCE{_START,_END}) for
    extra sequence 5' or expected start or 3' of expected stop 
  * adds new *mutspst{5,3}* alerts (MUTATION_AT_SPLICE_SITE) for
    unexpected non-canonical donor splice site (not GT) at 5' end
    of intron or acceptor splice site (not AG) at 3' end of intron.
  * protein validation using blastx now selects either longest or
    best-scoring alignment based on which yields fewer alerts.
    The `v-annotate.pl --xlongest` option has been removed as it is now
    unnecessary. 
  * makes alert exception support more consistent and adds exceptions
    for low similarity alerts (*lowsim**). See
    [documentation/annotate.md#exceptions](documentation/annotate.md#exceptions)
    for details.
  * improves CM-based alignment of extra sequence at 5' and 3' ends 
    using cmalign from infernal 1.1.5
  * improves detailed error message for *cdsstopn* alert when CDS is 3'
    truncated 
  * overhauls `miniscripts/build-add-to-blast-db.pl` for adding new
    proteins to model's blastx protein library
  * adds support for sig_peptides in `v-build.pl`
  * adds detailed tutorial on advanced model building using RSV as an
    example in [documentation/advbuild.md](documentation/advbuild.md#top)
  * adds `count-ambigs.pl`, `longest-N-stretch.pl` and
    `esl-alipid-per-seq-stats.pl` perl scripts to `miniscripts/`. These
    are used in the advanced model building tutorial.

  bug fixes:
  * fixes bug with reporting `codon_start` and truncation status of
    multi-segment CDS if at least one segment is completely missing
    due to truncation (github issue #72)
  * fixes bug in reporting of early stops in multi-segment CDS (github
    issue #71)
  * fixes bug preventing reporting of in-frame early stop codon
    (*cdsstpon*) if they are the final 3 nt of the sequence (github
    issue #70)

  other changes:
  * updates dependencies installed with VADR:
    - blast+ version 2.15.0
    - infernal version 1.1.5
    - hmmer version 3.4
    - sequip version 0.10
    - minimap2 version 2.26
    - fasta version 36.3.8h (unchanged)
---

### VADR 1.5.1 release (February 2023): Bug fix release
  * fixes bug that caused a failure during blastx parsing in rare
    cases, found during RSV testing. Logged as github issue #68.
  * fixes bug that caused incorrect frameshift alert details in rare
    cases. Logged as github issue #69.

---

### VADR 1.5 release (September 2022): Major update
  * adds support for minimap2-based determination of seeds as an
    alternative to blastn-based seeds with the `v-annotate.pl --minimap2` option
  * installation now installs minimap2 v2.24
  * adds two columns to .sda suffixed output files with information
    relevant if `--minimap2` used
  * fixes a bug related to processing of blastn output when top
    scoring hit is on the reverse strand
  * fixes a bug that caused incorrect sequence coordinates to be 
    reported for insertnn alerts on the reverse strand

---

### VADR 1.4.2 release (July 2022): Minor update
  * adds new *lowsim{5,3,i}l* alerts
    (LOW_FEATURE_SIMILARITY{_START,_END}) for long (>=30 nt by
    default) regions of low similarity, and modifies *lowsim{5,3,i}n*
    alerts to be non-fatal for misc_featurizable features
    (`misc_not_failure:"1"` in modelinfo file)
  * modifies installation of FASTA to allow alignment of sequences up
    to 250Kb with glsearch (previously 40Kb limit) and increases
    maximum allowed filename length
  * adds `--r_lowsim{ok,xf,xl,xd}` options to `v-annotate.pl` to allow not
    reporting *lowsim** alerts within identified N-rich regions and
    controlling related thresholds
  * fixes a bug with `-r` in that causes a *cdsstopp* alert to be
    erroneously reported in rare situations (github issue #58)
  * fixes a bug with `-s` or `-r` that can cause `parse_blast.pl` to fail if
    the blastn alignment is plus/minus for query/subject and the final
    alignment line length is exactly 1 nt (github issue #61)

---

### VADR 1.4.1 release (January 2022): Bug fix release
  * fixes bug that prevented reporting of some *dupregin* alerts
    (DUPLICATE_REGIONS) previously reported in vadr 1.3 and earlier
    versions; only relevant when `-s` is used.
  * *nmiscftr* alert (TOO_MANY_MISC_FEATURES) now only reported if 
    a sequence has >= 4 misc_features due to 'misc_not_failure' 
    attributes in model info file. Previously a sequence with >=
    3 misc_features caused a *nmiscftr* alert. (Default value of
    `--nmiscftrthr` changed from 3 to 4.)

---

### VADR 1.4 release (December 2021): Major update

  `v-annotate.pl` changes summary:
  * frameshift detection and alerts have changed
  * how blastn is used with the `-s` and `-r` options has changed
  * alerts related to ambiguous nucleotides at beginning/end of
    sequences and features have changed
  * with `-r` option, N-rich sequence regions of unexpected lengths 
    may now be replaced with expected nucleotides from reference
    in some situations
  * alerts related to early stop codons (*cdsstopn*, *mutend**) are now 
    detected and reported in some situations for truncated CDS
  * `is_deletable` field for features now supported in model info file
    for to allow a feature to be completely deleted without triggering
    a fatal deletins alert (triggers non-fatal deletina alert instead)
  * adds support for 'alternative features' with 
    `alternative_ftr_set` and `alternative_ftr_set_subn` fields for
    features in model info files
  * adds support for excluded regions from frameshift and
    indefinite strand (*indfstrn*) and duplicate region (*dupregin*)
    alerts with `frameshift_exc`, `indfstrn_exc` and `dupregin_exc`
    fields for features in model info files

  bug fixes: 
  * fixes bug related to parantheses in feature product strings
    (github issue #47)

  other changes:
  * updates version of BLAST+ dependency installed with vadr to
    2.12.0+

  more detail on some `v-annotate.pl` changes:
  * frameshift detection and alerts have changed: 
    - 'expected' frame now defined as frame of first nucleotide in a
      CDS, and 'shifted' regions are any regions (above length
      thresholds) that differ from expected. Old (v1.3) definition of
      'dominant' frame as frame that most nucleotides in a CDS exist
      in is abandoned.
    - *fst{hi,lo,uk}cf5* and *fst{hi,lo,uk}cf3* alerts for frameshifts at
      5' and 3' end no longer exist, partly because shifted regions at
      the 5' end of CDS are no longer possible. These alerts are
      replaced by *fst{hi,lo,uk}cft* alerts for frameshifts that are not
      restored before the end of a CDS. *fst{hi,lo,uk}cfi* alerts still
      exist for frameshifts that are restored before the end of a CDS.
    - frameshift 'alert detail' in `.alt` and `.alt.list` files has been
      changed to include information on the mutation that causes the
      frameshift, the mutation that restores frame (if any), and a
      summary string showing the frame and length of all regions in
      the CDS that are in a different frame.

  * how blastn is used with the `-s` and `-r` options has changed:
    - with `-s`, entire top-scoring blastn HSP (with indels) is now used
      as a seed (with some caveats to avoid large gaps and gaps in
      start/stop codons) and fixed for the downstream global alignment of each
      sequence. Previously, only longest ungapped region in the
      top-scoring HSP was used as the seed. This leads to faster
      processing of some sequences. 
   - default blastn parameters changed to:
     `-word_size 7 -gapopen 2 -gapextend 1 -reward 1 -penalty -2
      -xdrop_gap_final 110`
     Previously (vadr 1.1 to 1.3) only `-word_size 7` was used, so
     blastn parameters used were implicitly (mostly defaults):
     `-word_size 7 -gapopen 0 -gapextend 2.5 -reward 1 -penalty -2
      -xdrop_gap_final 100`
     This leads to more desired gap placement for some sequences and
     more replacement of stretches of Ns with `-r` for some sequences.

  * alerts related to ambiguous nucleotides at beginning/end of
    sequences and features have changed:
    - all ambiguous nucleotides are now treated as Ns were previously
      treated. This impacts alerts *ambgnt{5,3}s*, *ambgnt{5,3}f*, and
      *ambgnt{5,3}c*. The short description/error for these alerts was
      modified to have 'AMBIGUITY' instead of 'N'
      (e.g. 'AMBIGUITY_AT_START' replaces 'N_AT_START').
    - new *ambgcd5c* (AMBIGUITY_IN_START_CODON) added and reported when
      5' complete CDS has a start codon that begins with a canonical
      nucleotide but that includes an ambiguous nt. This alert makes
      it so that no other start codon alert (e.g. *mutstart*) will be
      reported.
    - new *ambgcd3c* (AMBIGUITY_IN_STOP_CODON) added and reported when
      3' complete CDS has a stop codon that ends with a canonical
      nucleotide but that includes an ambiguous nt. This alert makes
      it so that no other stop codon alert (e.g. *mutendcd*) will be
      reported.
    - *ambgcd5c* and *ambgcd3c* impact CDS coordinate trimming in feature
      table output in that all 3 nt of a start or stop codon are
      considered ambiguities (feature coordinates will not include 
      the start and/or stop codon)

  * with `-r` option, N-rich sequence regions of unexpected lengths 
    may now be replaced with expected nucleotides from reference
    in some situations
    - if difference between expected and actual length is <= 10 nt,
      the region is 'aligned' by flushing sequence region left or
      right with respect to reference and counting matches with
      expected reference. If >= 1 non-N exists and >= 0.75 fraction
      of non-Ns match the expected nt in the reference by flushing
      either left or right the region is replaced. 
      Relevant information in `.rpn` output file has
      been expanded.

---

### VADR 1.3 release (July 2021): Major update

  v-annotate.pl changes:
  * adds new alerts and new options for controlling alert
    thresholds. In many cases this is by splitting existing alerts
    and/or options into multiple options for greater user control.
     adds separate options for controlling length thresholds for
      *lowsim{5,3,i}s* vs *lowsim{5,3,i}f* alerts (`--lowsim5term` split
      into `--lowsim5seq` and `--lowsim5ftr`; `--lowsim3term` split into
      `--lowsim3seq` and `--lowsim3ftr`; `--lowsimint` split into
      `--lowsimiseq` and `--lowsimiftr`;)
    - splits alerts *indf{5,3}loc* alerts related to indefinite
      annotation into *indf{5,3}lcc* (coding) and
      *indf{5,3}lcn* (non-coding) for more control over these alerts
      (INDEFINITE_ANNOTATION_START,END) for coding versus non-coding
      features. Adds options to control each alert threshold
      separately. 

- splits frameshift alerts into separate 5', 3' and internal instances
      depending on where they occur in CDS. Specifically
      *fst{hi,lo,uk}cnf* split into *fst{hi,lo,uk}{5,3,i}cf*. Different
      length thresholds can be set for each 5', 3' and internal with
      options: `--fstmminnt5`, `--fstminnt3` and `--fstminnti`.

- list of new alerts in v1.3 and related alerts from v1.2 that no
      longer exist:  

      new 1.3 alert | related 1.2 alert (no longer exists) | alert description
      ------------- | ------------------------------------ | -----------------
      *fsthicf3*    | *fsthicnf* | POSSIBLE_FRAMESHIFT_HIGH_CONF
      *fsthicf5*    | "          | "
      *fsthicfi*    | "          | " 
      *fstlocf3*    | *fstlocnf* | POSSIBLE_FRAMESHIFT_LOW_CONF
      *fstlocf5*    | "          | "
      *fstlocfi*    | "          | "
      *fstukcf3*    | *fstukcnf* | POSSIBLE_FRAMESHIFT
      *fstukcf5*    | "          | "
      *fstukcfi*    | "          | "
      *indf3lcc*    | *indf3loc* | INDEFINITE_ANNOTATION_END
      *indf3lcn*    | "          | "
      *indf5lcc*    | *indf5loc* | INDEFINITE_ANNOTATION_START
      *indf5lcn*    | "          | "
      *lowsim3c*    | *lowsim3f* | LOW_FEATURE_SIMILARITY_END
      *lowsim3n*    | "          | "
      *lowsim5c*    | *lowsim5f* | LOW_FEATURE_SIMILARITY_START
      *lowsim5n*    | "          | "
      *lowsimic*    | *lowsimif* | LOW_FEATURE_SIMILARITY
      *lowsimin*    | "          | "

  * adds information, including sequence and model coordinates, to
    output files related to alerts: 
    - modifies `.alt` file format by adding four fields: `seq coords`,
      `seq len`, `mdl coords` and `mdl len` 
    - modifies `.alt.list` file format by adding four fields:
      `model`, `feature type`, `seq coords` and `mdl coords`
    - adds feature type, sequence coords and model coords to 
      error lines of `.fail.tbl` files
    - various changes to detailed alert messages, mainly to avoid
      redundancy with information in the new sequence and model 
      coordinate fields

  * adds markdown documentation file for "Explanations and examples of
    `v-annotate.pl` detailed alert and error messages" in 
    [`documentation/alerts.md`](documentation/alerts.md#top).

  * with `--keep` or `--out_stk`, output stockholm alignment files now
    include per-column reference model position annotation

  * fixes bug that sometimes caused the incorrect model strand to be
    output in model coordinates in `.ftr` files 

  * slightly modifies how N-replacment works with `-r`: 
    - sets different minimum fraction of Ns in a region for
      replacement for internal regions (0.5) and regions at the end of a
      sequence (0.25). Previously both values were 0.25. The options
      `--rminfracti` and `--rminfract5` and `--rminfract3` allow user to
      change this. 
    - allows some overlap in blastn hits when identifying candidate
      regions for N replacment with `-r` (github issue #37)

  * with `--split`, makes splitting of small sequence files more
    efficient by placing a minimum of one sequence into each chunk 
   
  `v-build.pl` changes:
  * fixes bug that allows use of blastn `.fa` database in model
    directory created by `v-build.pl` 

---

### VADR 1.2.1 release (June 2021): Bug fix update

  * The `vadr-install.sh` script was updated in two ways:
    - to download and build the
      FASTA package from github instead of downloading pre-built
      executables from 
      https://faculty.virginia.edu/wrpearson/fasta/executables/
      which has been decommissioned since the v1.2 release.
    - to enable two step installation: download necessary files in 
      step 1 and build programs in step 2 (github issue #36).
  * NO changes at all were made to the code between versions v1.2 and
    v1.2.1 so results from v1.2 and v1.2.1 should be identical.  There
    is no need to upgrade to v1.2.1 from v1.2 if you already have v1.2
    installed.

---

### VADR 1.2 release (April 2021): Major update

  v-annotate.pl changes:
  * adds support for an alternative alignment program, glsearch from
    the FASTA software package; FASTA is now installed by the
    `vadr-install.sh` script. glsearch drastically reduces the maximum
    amount of memory needed for alignment, especially for viruses >
    20Kb, e.g. SARS-CoV-2. glsearch is used instead of the default
    cmalign program when the --glsearch option is used.
  * adds support for splitting up the input fasta file into chunks and
    processing each chunk independently and then combining results
    before exiting to reduce maximum memory usage by invoking the
    `--split` option.
  * adds support for parallelization using multiple threads (<n>
    threads) with the `--cpu <n>` option. Currently only works in
    combination with `--split` or `--glsearch`.
  * the default set of models, which previously was caliciviruses and
    flaviviruses, has been split into two separate model sets and the
    default set is now only caliciviruses. Both sets still installed
    by default and flaviviruses models can be used with the `--mkey
    flavi --mdir $VADRMODELDIR/vadr-models-flavi` options.
  * some rare errors related to start and stop codons that can be
    corrected by doctoring (i.e. slightly changing) the alignment
    computed by cmalign or glsearch are now corrected which removes
    the errors.  
  * slightly improved detailed error messages for MUTATION_AT_END
    errors to indicate positions of full codon
  * expensive validation of CM file is no longer performed by default,
    but can still be with the `--val_only` option
  * updates `.ftr` format by adding `par idx` field for parent index of
    feature

  `v-build.pl` changes:
  * nucleotide blastn database is now built from DNA sequence file,
    not `cmemit -c` consensus sequence as it was previously

  Other changes:
  * updates versions of Bio-Easel dependency installed with vadr to
    Bio-Easel 0.14

---

### VADR 1.1.3 release (February 2021): Minor update

  v-annotate.pl changes:
  * adds support for allowing sequences to pass with some
    feature-specific fatal alerts for features with
    `misc_not_failure:"1"` listed in input modelinfo file.
    Originally implemented to allow SARS-CoV-2 sequences with certain
    ORF8 errors to still pass. More information in
    documentation/annotate.md.
  * *indf5loc* and *indf3loc* alerts no longer reported for CDS or
    features with identical coordinates to a CDS (e.g. gene) because
    these are subject to more stringent tests involving start/stop
    codons 
  * improved detailed error messages for CDS_HAS_STOP_CODON errors
    when predicted CDS have lengths that are not a multiple of 3
  * outputs separate fasta files of all passing seqs and all failing
    seqs, can be turned off with `--out_nofasta`
  * fixes bug with -r when number of leading 5' Ns exceeds expected
    number as determined by alignment to best-matching model 
    (github issue #30)
  * with -p, qsub commands now execute a shell script with relevant
    command instead of including command in qsub call, allowing
    arbitrarily long commands and removing need for --longdir option.

  Other changes:
  * updates versions of dependencies installed with vadr to:
    - infernal 1.1.4 (allowing `v-build.pl` to build large >25Kb models,
      e.g. coronaviridae)
    - hmmer 3.3.2
    - ncbi-blast 2.11.0+
    - Bio-Easel 0.13
    - sequip 0.08

---

### VADR 1.1.2 release (November 2020): Minor update

  * adds v-annotate.pl option `--mlist` to specify only a subset of
    models in the model info file be used
  * adds v-annotate.pl option `--msub` to substitute models after the
    classification stage
  * adds v-annotate.pl option `--xsub` to substitute blast dbs for the
    blastx protein validation stage
  * adds v-annotate.pl options to separately modify minimum length for
    *lowsim5s/lowsim5f* and *lowsim3s/lowsim3f* alerts 
  * adds 'benchmark mode' for `v-test.pl` with `-m` that produces output
    detailing differences between expected and observed output files
  * enforces that model names not include '(' or ')' (github issue
    #22)
  * fixes bug in install script that prevented building on some Ubuntu
    OS versions (github issue #24)

---

### VADR 1.1.1 release (July 2020): Minor update

  * in feature table output (only) features that start and/or end with
    one or more ambiguous 'N' nucleotides now have their start and
    stop positions 'trimmed' to the first or final non-N to be
    consisent with how GenBank annotates such features, and adds
    related `--noftrtrim` and `--notrim` options to turn this off for some
    or all types of features
  * in `.ftr` output file, adds two new columns that list number of
    consecutive Ns at beginning and end of each feature (often 0)
  * adds *ambgnt5c*, *ambgnt3c* alerts for CDS features that start/end
    with one or more Ns, non-fatal by default
  * adds *ambgnt5f*, *ambgnt3f* alerts for non-CDS features that start/end
    with one or more Ns, non-fatal by default
  * adds *ftskipfl* alert for rare case that >= 1 per-feature fatal
    alerts exist, but none of those features are included in the
    output feature table
  * adds *deletinf* alert for a sequence that has a feature with a
    complete segment deleted, fatal by default
  * adds *deletins* alert for a sequence that has a complete feature
    deleted, fatal by default
  * sequence names must now be 50 characters or less to be consistent
    with GenBank submission rules, adds `--noseqnamemax` option to relax
    this restriction (github issue #12)
  * fixes bug with deleted features causing `v-annotate.pl` to fail
    (github issue #21) 
  * fixes bug with `-s` and duplicate blastn hits in models with
    repetitive regions (github issue #13)

---

### VADR 1.1 release (May 2020): Major update
  * adds `-s` option for accelerating `v-annotate.pl`, using fixed
    alignment regions derived from blastn, mainly useful for
    SARS-CoV-2 annotation
  * adds `-r` option for `v-annotate.pl` for replacing Ns with expected
    nucleotides where possible, motivated by the high fraction of Ns
    in many SARS-CoV-2 sequences
  * adds `--hmmer` option for profile HMM based protein validation
  * makes *fsthicnf* alert fatal by default
  * adds *ambgnt5s* and *ambgnt3s* alerts, non-fatal by default
  * several bug fixes and other less significant new options
  * additional tests 

---

### VADR 1.0.6 release (April 2020): Bug fix release
* protein_id qualifiers now accession-only unless `--forceid` used.
* `--execname` option added to v-{annotate,build,test}.pl

---

### VADR 1.0.5 release (March 2020): Minor update
* adds `protein_id` qualifiers to CDS and mat_peptide
  features in output feature tables.

---

### VADR 1.0.4 release (March 2020): Bug fix release
* fixes installation test (`do-install-tests-{local,parallel}.sh`),
  which failed in 1.0.3.

---

### VADR 1.0.3 release (March 2020): Minor update
* Adds frameshift detection capability with associated fsthicnf and
  fstlowcnf alerts, as non-fatal alerts.
* Several bug fixes to previously untested code related to negative
  strand and multisegment features.
* More tests (entoy100a model).

---

### VADR 1.0.2 release (January 2020): Bug fix release
* Minor update: CDS features that are 5' truncated but not 3'
  truncated are now inspected for a valid stop codon (*mutendcd* alert
  reported if stop is invalid). Also, adds more informative error
  message for *mutstart* alerts.

---

### VADR 1.0.1 release (December 2019): Minor update
* Minor update: adds `--nomisc` option to `v-annotate.pl` for
  preventing conversion of some types of features to `misc_feature` if
  they have fatal alerts. 

---

### VADR 1.0 release (November 2019): First major release
* The version used in the [VADR manuscript currently in press at BMC
  Bioinformatics.](https://www.biorxiv.org/content/10.1101/852657v2)

---

For more information, see the [git log for the develop
branch](https://github.com/NLM-DIR/vadr/commits/develop).

