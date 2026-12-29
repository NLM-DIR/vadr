# <a name="top"></a> `v-scan.pl` example usage and command-line options

* [Quickstart `v-scan.pl` examples](#quickstart)
* [The `v-scan.pl` config file](#config)
  * [adding libraries to the config file](#add2config)
  * [printing information from the config file](#printinfo)
* [Walk-throughs of `v-scan.pl` examples](#longwalk)
  * [running `v-scan.pl` when all sequences are expected to match one unknown model library (mode 1)](#mode1)
  * [running `v-scan.pl` when sequences may match multiple models libraries (mode 2)](#mode2)
    * [rescanning sequences that match no library with HMMs](#clsfb)
    * [combined output files created with `-m`](#combined)
  * [running `v-scan.pl` when all sequences are expected to match one known model library (mode 3)](#mode3)
* [`v-scan.pl` command-line options](#options)
  * [basic options](#options-basic)
  * [options for specifying which model libraries to use](#options-libraries)
  * [options controlling the random sampling of sequences](#options-sampling)
  * [options for listing information from the config model or about models and exiting](#options-listing)
* [Using the list options](#listexamples)

---

## Quickstart `v-scan.pl` examples <a name="quickstart"></a>

`v-scan.pl` can be run in 3 modes:

1. model library is unknown but all sequences are expected to match to
   the same library, run like: `v-scan.pl <fasta file to annotate>
   <output directory to create>`. For example:

   ```
   v-scan.pl $VADRSCRIPTSDIR/documentation/scan-files/n5.fa vs-n5
   ```

   After running the output files will be in the newly created directory
   `vs-n5`.

2. model libraries are unknown and sequences may match to different
libraries, same as above but add the `-m` option:

   ```
   v-scan.pl -m $VADRSCRIPTSDIR/documentation/scan-files/m5.fa vs-m5
   ```

3. model library is known and all sequences are expected to match to
it, same as 1 but use the `--only` option:

   ```
   v-scan.pl --only norovirus $VADRSCRIPTSDIR/documentation/scan-files/n5.fa vs-n5-only
   ```

---

## `v-scan.pl` config file<a name="config"></a>

<a name="config"></a> `v-scan.pl` can be used to annotate sequences
that match to one or more VADR model libraries. `v-scan.pl`
determines which model library to use for the input sequences and then
calls `v-annotate.pl` to annotate all sequences that match to that
model library. It will supply `v-annotate.pl` with the command-line
options specific for that model library read from the input config
file.

 `v-scan.pl` requires a 'config' file that lists information on the
model libraries it will use. The config file that will be used 
will be stored in the `$VADRCONFIGFILE` environment variable after the
[installation procedure](install.md#top). If you want you can modify
this file or modify a copy of it, and specify that a different file
`<s>` be used by using the `-c <s>` option to `v-scan.pl` or by
changing the value of `$VADRCONFIGFILE` to point to a different file. 

Here is the config file that is included with VADR and is used by
default in [vadr/vadr.config](../vadr.config) with
comment lines removed for brevity (all lines that begin with a `#` are
comment lines):

```
dengue    $VADRINSTALLDIR/vadr-models-flavi    --split --cpu 1 --group Dengue --nomisc --noprotid --mkey flavi -r
hcv       $VADRINSTALLDIR/vadr-models-flavi    --split --cpu 1 -r --mkey flavi --group HCV --ncf drop
zika      $VADRINSTALLDIR/vadr-models-zika     --split --cpu 1 -r --nomisc --r_file $MDIR/zika.rpn.fa --nosub --lowsim5ftr 15 --lowsim3ftr 15 --ncf drop
flavi     $VADRINSTALLDIR/vadr-models-flavi    --split --cpu 1 -r --nomisc --mlist $MDIR/flavi-no-zika.mlist --ncf drop
norovirus $VADRINSTALLDIR/vadr-models-calici   --split --cpu 1 --group Norovirus --nomisc --noprotid --mkey calici -r
calici    $VADRINSTALLDIR/vadr-models-calici   --split --cpu 1 -r --nomisc --ncf drop
sarscov2  $VADRINSTALLDIR/vadr-models-sarscov2 --split --cpu 4 -s -r --nomisc --lowsim5seq 6 --lowsim3seq 6 --alt_fail lowscore,insertnn,deletinn --glsearch
corona    $VADRINSTALLDIR/vadr-models-corona   --split --cpu 1 -s -r --nomisc --lowsim5seq 6 --lowsim3seq 6 --alt_fail lowscore,insertnn,deletinn --glsearch --ncf drop --mnf_legacy
flu       $VADRINSTALLDIR/vadr-models-flu      --split --cpu 2 -r --atgonly --alt_fail extrant5,extrant3 --xnocomp --nomisc --forcegene
rsv       $VADRINSTALLDIR/vadr-models-rsv      --split --cpu 1 -r --xnocomp --nomisc --ncf drop
mpxv      $VADRINSTALLDIR/vadr-models-mpxv     --split --cpu 1 --glsearch --minimap2 -s -r --nomisc --r_lowsimok --r_lowsimxd 100 --r_lowsimxl 5000 --alt_pass discontn,dupregin --s_overhang 1000 --lowsim5seq 30 --lowsim3seq 30 --ncf drop
ebola     $VADRINSTALLDIR/vadr-models-ebola    --split --cpu 1 -r --nomisc --ncf drop
hpiv1     $VADRINSTALLDIR/vadr-models-hpiv/hpiv1  --split --cpu 1 -r --nomisc --ncf drop
hpiv2     $VADRINSTALLDIR/vadr-models-hpiv/hpiv2  --split --cpu 1 -r --nomisc --ncf drop
hpiv3     $VADRINSTALLDIR/vadr-models-hpiv/hpiv3  --split --cpu 1 -r --nomisc --ncf drop
hpiv4     $VADRINSTALLDIR/vadr-models-hpiv/hpiv4  --split --cpu 1 -r --nomisc --ncf drop
hmpv      $VADRINSTALLDIR/vadr-models-hmpv/hmpv   --split --cpu 1 -r --nomisc --ncf drop
hsv1      $VADRINSTALLDIR/vadr-models-hsv/hsv1    --split --cpu 1 -r -s --glsearch --nomisc --alt_pass dupregin,discontn,indfstrn,indfstrp --alt_mnf_yes insertnp --r_lowsimok --nmiscftrthr 10 --ncf drop
hsv2      $VADRINSTALLDIR/vadr-models-hsv/hsv2    --split --cpu 1 -r -s --glsearch --nomisc --alt_pass dupregin,discontn,indfstrn,indfstrp --alt_mnf_yes insertnp --r_lowsimok --nmiscftrthr 10 --ncf drop
229E      $VADRINSTALLDIR/vadr-models-hcov/229E   --split --cpu 1 -r -s --glsearch --nomisc --ncf drop
NL63      $VADRINSTALLDIR/vadr-models-hcov/NL63   --split --cpu 1 -r -s --glsearch --nomisc --ncf drop
HKU1      $VADRINSTALLDIR/vadr-models-hcov/HKU1   --split --cpu 1 -r -s --glsearch --nomisc --alt_pass discontn --ncf drop
OC43      $VADRINSTALLDIR/vadr-models-hcov/OC43   --split --cpu 1 -r -s --glsearch --nomisc --alt_pass discontn --ncf drop
mev       $VADRINSTALLDIR/vadr-models-mev/mev     --split --cpu 1 -r --nomisc --indefclass 0.01 --ncf drop
muv       $VADRINSTALLDIR/vadr-models-muv/muv     --split --cpu 1 -r --nomisc --indefclass 0.025 --ncf drop
hav       $VADRINSTALLDIR/vadr-models-hav/hav     --split --cpu 1 -r --nomisc --ncf drop
hrvA      $VADRINSTALLDIR/vadr-models-hrv/hrvA    --split --cpu 1 -r --nomisc --r_file $MDIR/hrvA.rpn.fa --nn_lowidclass 0.85 --ncf drop
hrvB      $VADRINSTALLDIR/vadr-models-hrv/hrvB    --split --cpu 1 -r --nomisc --r_file $MDIR/hrvB.rpn.fa --nn_lowidclass 0.85 --ncf drop
hrvC      $VADRINSTALLDIR/vadr-models-hrv/hrvC    --split --cpu 1 -r --nomisc --r_file $MDIR/hrvC.rpn.fa --nn_lowidclass 0.85 --ncf drop
evA       $VADRINSTALLDIR/vadr-models-ev/evA      --split --cpu 1 -r --nomisc --r_file $MDIR/evA.rpn.fa --ncf drop
evB       $VADRINSTALLDIR/vadr-models-ev/evB      --split --cpu 1 -r --nomisc --r_file $MDIR/evB.rpn.fa --ncf drop
evC       $VADRINSTALLDIR/vadr-models-ev/evC      --split --cpu 1 -r --nomisc --r_file $MDIR/evC.rpn.fa --ncf drop
evD       $VADRINSTALLDIR/vadr-models-ev/evD      --split --cpu 1 -r --nomisc --r_file $MDIR/evD.rpn.fa --ncf drop
```
(Each line prefixed with `#` is a comment line and is ignored by
`v-scan.pl`.) All other lines have 3 or more fields:

| idx      | field               | description |
|----------|---------------------|-------------| 
|   1      | `<options key>`     | name for this library, a unique key that will be used for naming `v-scan.pl` output files, cannot contain whitespace |
|   2      | `<model directory>` | path to the model directory that includes all model files for this library, the same model directory can be used for multiple `<options key>` values, cannot contain whitespace |
| 3 to end | `<options string>`  | the `v-annotate.pl` options that should be used for sequences matching this `<options key>` library during the annotation stage of `v-scan.pl`; this must contain `--mkey <s>` if the model files in the `<model directory>` are named with a key other than the `<options key>`, an example is the use of `--mkey calici` for the `norovirus` `<options key>` in the example file above; may contain whitespace |

Note that in the above example config file, both `dengue` and `hcv`
`<options key>` values use the `flavi` model library. We can tell this
because `--mkey flavi` exists in the `<options string>` for the lines
beginning with `dengue` and `hcv`, *and* because the `<model directory>` is the
same for all three of `dengue`, `hcv` and `flavi`. Similarly
`norovirus` uses the `calici` library.

Multiple `<options string>` values can use the same model libraries
because sometimes we may want to use different `v-annotate.pl` options
for different models within those libraries. In the example of
`dengue`, `hcv`, and `flavi`, you can see that `dengue` uses the
`--noprotid` and `--group Dengue` options, where as `hcv` and `flavi`
use different options. All sequences that match to `dengue` will be
annotated by `v-annotate.pl` using the `dengue` options, all sequences
that match to `hcv` will be annotated using the `hcv` options, and all
sequences that match to `flavi` will be annotated using the `flavi`
options.

The way that sequences are *matched* to an `<options key>` is as
follows: in the `v-scan.pl` classification stage, each sequence is
scanned against each unique model library from the config file. In
the example config file, this is only two model libraries:

1. the `flavi` model library, with files named with the key `flavi`
(e.g. `flavi.minfo`) in the directory
`$VADRINSTALLDIR/vadr-models-flavi`.

2. the `calici` model library, with files named with the key `calici` 
(e.g. `calici.minfo`) in the directory
`$VADRINSTALLDIR/vadr-models-calici`.

The `dengue` and `hcv` `<options key>` values use the `flavi` library due to
the `--mkey flavi` in their `<options string>`, and `norovirus` 
uses the `calici` library due to `--mkey calici` in its `<options string>`.

Then, when parsing the output for the scan against the `flavi`
library, sequences are matched to `dengue` or `hcv` by
checking if the best matching model for each sequence matches to
`dengue` or `hcv` (`flavi` itself is the default `<options key>`, used for any
sequence that matches neither `dengue` nor `hcv`, as described below). A
model matches to an `<options key>` if
its `model name`, `group` or `subgroup` is identical to that `<options key>`
*after lowercasing and removing all
special characters* from the name, group or subgroup. For example, if a
sequence's best matching model is `NC_001477` which has `group` defined
as `Dengue` in the `flavi.minfo` file (relevant line below)
```
MODEL NC_001477 blastdb:"NC_001477.vadr.protein.fa" group:"Dengue" length:"10735" subgroup:"1"
```
then that sequence will match to `dengue` and
that sequence will then be annotated with `v-annotate.pl` using the
`dengue` `<options string>`. Or, if a sequence matched to a model
named `HCV!` then it would match to `hcv` because `HCV!` becomes `hcv`
after making it lowercase and removing all special (non-alphanumeric)
characters. Any sequence that matches best to a model in the `flavi`
library that does not match either `dengue` or `hcv` in this way will
match to `flavi` and `v-annotate.pl` will be used with the `flavi`
options string to annotate it.

Similarly, when parsing the output for the scan against the `calici`
library, sequences are matched to either `norovirus` or `calici` in
the same way. 

Model libraries do not have to be nested in this way. Each `<options
key>` in the config file can pertain to its own unique model library. 

#### Modifying the `--split` and `--cpu <n>` options 

Note that in the default config file shown above, each `<options
string>` includes the `--split` and `--cpu <n>` options with `<n>`
varying between `1`, `2` and `4`. These options are used to
parallelize processing in `v-annotate.pl` across `<n>` threads. If you
prefer to run non-threaded, you can remove these two options from all
the lines of the config file. You should also potentially change the
number of threads that are used for each `<options key>` by modifying
`<n>` after considering how much RAM you have on your computer The
suggested amount of RAM **per thread** for each virus is:

| options key | recommended RAM per thread |
|-------------|----------------------------|
| sarscov2    | 2Gb |
| flu         | 4Gb |
| dengue, hcv, zika, flavi, norovirus, calici, corona, mpxv | 8Gb |
| rsv         |  16Gb |
| ebola       |  22Gb |
| hpiv (hpiv1-3: 15Gb; hpiv4: 19Gb) | 15-19Gb |
| mev | 16Gb |
| muv | 15Gb |
| hmpv | 12Gb |
| hav, hrv, ev | 4Gb |
| hsv, hcov | 1Gb |

#### Adding libraries to the config file<a name="add2config"></a>

The config file included with VADR also has lines for the third-party
Greninger lab model libraries (hpiv, hmpv, hsv, hcov, mev, muv, hav,
hrv and ev; see the
[wiki](https://github.com/NLM-DIR/vadr/wiki/Available-VADR-model-files)),
which `vadr-install.sh` does not install. `v-scan.pl` skips (with a
warning) any line whose model directory does not exist, so to use one of
these libraries, download it into `$VADRINSTALLDIR/vadr-models-<lib>/`
as its own instructions describe.

You can download or build additional vadr model libraries and add them
to the config file or make your own config file. To use a different
config file `<s>` use the `-c <s>` option. The list of available VADR
models and an example config file that uses them all is 
[here](https://github.com/NLM-DIR/vadr/wiki/Available-VADR-model-files).

#### Printing information from the config file<a name="printinfo">

Several command-line options exist for outputting information from the 
config file, and on the models that are in the libraries listed in the
config file: `--l_all`, `--l_lib <s>`, `--l_dir`, `--l_opt` and
`--l_mdl`. Examples of these can be found [below.](#listexamples)

---

## Walk-throughs of `v-scan.pl` examples <a name="longwalk"></a>

This section includes more detailed information on how to use
`v-scan.pl` and understand its output.

To determine the command-line usage of 
`v-scan.pl` (or any VADR script), use the `-h` option, like this:

```
v-scan.pl -h 
```

You'll see something like the following output:
```
# v-scan.pl :: scan and annotate sequences against VADR model libraries 
# VADR 1.8 (Dec 2026)
# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
# date:    Tue Dec  8 15:47:54 2026
#
Usage: v-scan.pl [-options] <fasta file to annotate> <output directory to create>
```

The first few lines are the banner which show the name of the VADR
script being run along with the version and release date. This is
followed by the time and date the command was executed.  The `Usage:`
line details the expected command line arguments.  `v-scan.pl` takes
as input two command line arguments, a fasta file with sequences to
analyze and annotate (`<fasta file to annotate>`) and the name of the
output directory you want it to create (`<output directory to
create>`) and populate with output files.

After that comes a list of all available command-line options. These
are explained in more detail [below](#options).

---

### Running `v-scan.pl` (mode 1)<a name="mode1"></a>

<a name="examplebasic"></a>Below is an example `v-scan.pl` command
run in mode 1, where all sequences are expected to match to a single
model library (using our default config file this would mean either
'flavi' or 'calici') but that library is unknown. For this example we
will use the sequence file [vadr/documentation/scan-files/n5.fa](scan-files/n5.fa)
that includes 5 norovirus sequences, and we will create the directly 
`vs-n5`:

```
v-scan.pl $VADRSCRIPTSDIR/documentation/scan-files/n5.fa vs-n5
```

The standard output of `v-scan.pl` that is printed to the screen
(which is also output to the `.log` output file) begins with the
banner and date again followed by a list of relevant environment
variables, the command line arguments used and any command line
options used:

```
# date:             Tue Sep  2 14:16:40 2025
# $VADRCONFIGFILE:  /home/nawrocki/vadr-install-dir/vadr.config
# $VADRSCRIPTSDIR:  /home/nawrocki/vadr-install-dir
#
# sequence file:     /home/nawrocki/vadr-install-dir/documentation/scan-files/n5.fa
# output directory:  vs-n5
```

No command line options were used in our example output, but if they
were information on them would have appeared after the `output
directory` line.

Next, information is output about each step the script is proceeding
through. When each step is completed, the elapsed time for that step
is output. 

`v-scan.pl` will use the default VADR config file
(`$VADRMODELDIR/default.vadr.config`) to analyze the sequences in
`n5.fa`, and will create an output directory named `vs-5` and populate
it with [many output files](formats.md#annotate).

The output of `v-scan.pl` lists the steps it takes: 

```
# Validating input                                             ... done. [    0.0 seconds]
# Sampling 3 sequences to use for classification               ... done. [    0.0 seconds]
# Scanning 3 sequences against flavi  library                  ... done. [    3.3 seconds]
# Scanning 3 sequences against calici library                  ... done. [    3.8 seconds]
```

After validating the input, `v-scan.pl` samples 3 sequences to use for
the classification stage. Only 3 sequences are used to make this stage
more efficient based on the assumption is that all the sequences will
be for the same model library. If `v-scan.pl` determines that more
than one model library is matched by the sampled sequences, then it
will fail with an error message indicating which libraries were
matched.  The `--s_nseq <n>` option will specify that `<n>` sequences
be sampled instead of 3, and the `--all` option will turn off sampling
and all sequences be used for classification. An example of allowing
multiple libraries to match with the `-m` option is below.

After the classification stage, all of the sequences will be annotated
using the matching library, which in this case is the `norovirus`
library:

```
# Annotating 5 sequences with norovirus model library          ... done. [   31.7 seconds]
# Generating tabular output                                    ... done. [    0.0 seconds]
```

```
# Summary of sequences matching norovirus:
#
#                                      num   num   num
#idx  model      group      subgroup  seqs  pass  fail
#---  ---------  ---------  --------  ----  ----  ----
1     NC_039475  Norovirus  GII          2     2     0
2     NC_039477  Norovirus  GII          2     2     0
3     NC_039476  Norovirus  GII          1     1     0
#---  ---------  ---------  --------  ----  ----  ----
-     *all*      -          -            5     5     0
-     *none*     -          -            0     0     0
#---  ---------  ---------  --------  ----  ----  ----
#
# Zero alerts reported for seqs matching norovirus.
```

And finally the output files are listed:

```
# norovirus library output printed to screen saved in:                              vs-n5.norovirus.vadr.log
# norovirus library list of executed commands saved in:                             vs-n5.norovirus.vadr.cmd
# norovirus library list and description of all output files saved in:              vs-n5.norovirus.vadr.filelist
# norovirus library esl-seqstat -a output for input fasta file saved in:            vs-n5.norovirus.vadr.seqstat
# norovirus library 5 column feature table output for passing sequences saved in:   vs-n5.norovirus.vadr.pass.tbl
# norovirus library 5 column feature table output for failing sequences saved in:   vs-n5.norovirus.vadr.fail.tbl
# norovirus library list of passing sequences saved in:                             vs-n5.norovirus.vadr.pass.list
# norovirus library list of failing sequences saved in:                             vs-n5.norovirus.vadr.fail.list
# norovirus library list of alerts in the feature tables saved in:                  vs-n5.norovirus.vadr.alt.list
# norovirus library fasta file with passing sequences saved in:                     vs-n5.norovirus.vadr.pass.fa
# norovirus library fasta file with failing sequences saved in:                     vs-n5.norovirus.vadr.fail.fa
# norovirus library per-sequence tabular classification summary file saved in:      vs-n5.norovirus.vadr.sqc
# norovirus library per-model tabular summary file saved in:                        vs-n5.norovirus.vadr.mdl
# norovirus library per-sequence tabular annotation summary file saved in:          vs-n5.norovirus.vadr.sqa
# norovirus library per-feature tabular summary file saved in:                      vs-n5.norovirus.vadr.ftr
# norovirus library per-model-segment tabular summary file saved in:                vs-n5.norovirus.vadr.sgm
# norovirus library per-alert tabular summary file saved in:                        vs-n5.norovirus.vadr.alt
# norovirus library alert count tabular summary file saved in:                      vs-n5.norovirus.vadr.alc
# norovirus library alignment doctoring tabular summary file saved in:              vs-n5.norovirus.vadr.dcr
# norovirus library replaced stretches of Ns summary file (-r) saved in:            vs-n5.norovirus.vadr.rpn
#
# Output printed to screen saved in:                   vs-n5.vadr.log
# List of executed commands saved in:                  vs-n5.vadr.cmd
# List and description of all output files saved in:   vs-n5.vadr.filelist
# per-model library tabular summary file saved in:     vs-n5.vadr.lib
#
# All output files created in directory ./vs-n5/
#
# Elapsed time:  00:00:38.82
#                hh:mm:ss
# 
[ok]
```

All of these files were created in the newly created directory
`vs-n5`. The files that include `norovirus` in their name were created
by `v-annotate.pl` and more information on those files and their
formats can be found [here](formats.md#annotate). The [`v-annotate.pl`
documentation](formats.md#lib) also includes a description of several of these files.

The final four files are the [`.log` file](formats.md#log), which is
the same as the standard output printed to the screen currently being
discussed, the [`.cmd` file](formats.md#cmd), and the [`.filelist`
file](formats.md#filelist) which lists the output files created by
`v-scan.pl`, and finally the [`.lib` file](formats.md#lib)
which explains how many sequences matched to each library in the
classification stage. 

---

### Running `v-scan.pl` (mode 2)<a name="mode2"></a>

If there may be sequences that match to multiple libraries in the
input fasta file, use the `-m` option, like this:

```
v-scan.pl -m $VADRSCRIPTSDIR/documentation/scan-files/m5.fa vs-m5
```

This will generate:
```
# Validating input                                             ... done. [    0.0 seconds]
# Scanning 5 sequences against flavi  library                  ... done. [    4.8 seconds]
# Scanning 5 sequences against calici library                  ... done. [    4.1 seconds]
# Annotating 1 dengue    sequences                             ... done. [   40.4 seconds]
# Annotating 1 flavi     sequences                             ... done. [   45.3 seconds]
# Annotating 2 norovirus sequences                             ... done. [   27.7 seconds]
# Annotating 1 calici    sequences                             ... done. [   17.3 seconds]
# Generating tabular output                                    ... done. [    0.0 seconds]
# Generating combined output files                             ... done. [    0.0 seconds]
#
# Summary of sequences matching each library:
#
#     options    model    num
#idx  key        key     seqs
#---  ---------  ------  ----
1     dengue     flavi      1
2     hcv        flavi      0
3     flavi      flavi      1
4     norovirus  calici     2
5     calici     calici     1
```

You may notice a few differences between the output with `-m`. First,
there is no sampling step, all sequences must be used for the
classification step because with `-m` multiple libraries may be matched and
we want to determine which library to use for annotating each
sequence. 

Also, following the summary of sequences matching each library, you
will see per-library summary statistics for each of the four libraries
matched, and a list of output sequences for each library.

#### Rescanning sequences that match no library with HMMs<a name="clsfb"></a>

The classification stage runs `v-annotate.pl --cls_only -s`, which
uses `blastn` to compare each sequence against the sequences of the
models in each library. A sequence matches a library only if it has a
`blastn` hit of at least 50 bits (by default). Short sequences, such as fragments
from variable regions of a genome, can lack such a hit to any library
even when the right library would annotate them without problems.

So with `-m`, if any sequences match no library in the classification
stage, `v-scan.pl` rescans just those sequences with the more
sensitive, but slower, HMM-based classification of `v-annotate.pl
--cls_only` (without `-s`), against each library that has a CM file
(libraries without one, which can only be used with `-s`, are not
rescanned; a library that has a CM file but not the `cmpress` index
files for it is not installed correctly, and `v-scan.pl` exits in error
before the classification stage). A sequence matches a library in the
rescan only if it has a hit of at least 20 bits; this threshold can be
changed with `--clsfb_minbit <x>`. Each sequence is then assigned to its
best-matching library in the same way as in the classification stage.
This adds one line per rescanned library to the output, for example:

```
# Rescanning 2 unmatched seqs against flavi          (HMM)     ... done. [   41.6 seconds]
```

Sequences that matched a library in the classification stage are not
rescanned, so the library they are annotated with is not affected.
Because the rescan is more sensitive, a sequence of a virus that is
not in any library may be assigned to a library for a related virus.
It will then be annotated with that library and will usually fail.
The rescan is skipped entirely when every sequence matches a library.
When it runs, it can take considerably longer than the
classification stage for libraries with large CM files. To turn it
off, use `--noclsfb`; sequences that match no library are then reported
as described [below](#combined) without being rescanned.

The rescan is only performed with `-m`.

#### Combined output files created with `-m`<a name="combined"></a>

With `-m`, `v-annotate.pl` is run once per matched library, and its
output files for each library are named `<outdir>.<key>.vadr.<suffix>`,
where `<key>` is the options key (e.g. `vs-m5.norovirus.vadr.alt.list`).
The sequences annotated with each library are in the fasta file
`<outdir>.<key>.fa`. 

`v-scan.pl` also creates the following files that combine the output
for all libraries. Each of these lists sequences in the same order as
the input fasta file:

| file | description |
|------|-------------|
| `<outdir>.vadr.slb`    | one line per input sequence, with the library it was annotated with, its best model, group and subgroup, whether it passed or failed and its fatal alert codes, see [here](formats.md#slb) |
| `<outdir>.vadr.alt.list`  | fatal alerts in the feature tables, same format as `v-annotate.pl` [`.alt.list` files](formats.md#altlist) |
| `<outdir>.vadr.pass.tbl`  | 5 column feature table for passing sequences |
| `<outdir>.vadr.fail.tbl`  | 5 column feature table for failing sequences, with notes on the fatal alerts |
| `<outdir>.vadr.pass.list` | list of passing sequences |
| `<outdir>.vadr.fail.list` | list of failing sequences |
| `<outdir>.vadr.pass.fa`   | fasta file of passing sequences |
| `<outdir>.vadr.fail.fa`   | fasta file of failing sequences |

These files are created by every `v-scan.pl -m` run, including runs in
which only one library or no library was matched, so that their names
do not depend on which libraries were matched. 

**Sequences that match no library:** with `-m`, a sequence that
matches no model library in the classification stage, including the
[HMM rescan](#clsfb), is not annotated
with any library, and so does not appear in any of the per-library
output files. Instead, `v-scan.pl` reports it in the combined files:
it is listed with the status `NO-MATCH` in the `.slb` file, and it
is treated as a failing sequence in the other combined files, with the
same `NO_ANNOTATION` alert that `v-annotate.pl` reports for a sequence
with no significant similarity to any model. That is, it is listed in
the `.fail.list` and `.fail.fa` files, it has a `NO_ANNOTATION` line in
the `.alt.list` file, and it has a feature table entry with a
`NO_ANNOTATION` note in the `.fail.tbl` file. The number of such
sequences is also reported in the standard output and `.log` file. A
sequence that only matched a library excluded with `--only` or `--skip`
(for example a calicivirus that is not a norovirus, when `--only
norovirus,flavi` is used) is reported the same way, and the `.log`
file names the excluded library it matched.

The detail at the end of the `NO_ANNOTATION` alert description (inside
`[]`) says why the sequence was not annotated. For a sequence that
matched no library:

```
SHUF1	-	-	*sequence*	NO_ANNOTATION	-	-	no significant similarity detected [no match to any model library]
```

and for a sequence that only matched an excluded library, which is
named by its options key (here `calici`):

```
NC_035675	-	-	*sequence*	NO_ANNOTATION	-	-	no significant similarity detected [only match was to excluded model library calici]
```

The `.fail.tbl` note for the sequence ends with the same detail.
These details differ from those that `v-annotate.pl` uses for its own
`NO_ANNOTATION` alerts, so a `NO_ANNOTATION` line written by
`v-scan.pl` can be told apart from one written by `v-annotate.pl`.

Without `-m`, the combined files are not created. In that case, if
only one library is matched by the sampled sequences, all sequences in
the input file are annotated with that library, and any that do not
match it are reported by `v-annotate.pl` in that library's output
files.

---

### Running `v-scan.pl` (mode 3)<a name="mode3"></a>

If you know which library your sequences will match to, you can use
the `--only` option, like this:

```
v-scan.pl --only norovirus $VADRSCRIPTSDIR/documentation/scan-files/n5.fa vs-n5-only
```

```
# Validating input                                             ... done. [    0.0 seconds]
# Annotating 5 sequences with norovirus model library          ... done. [   31.6 seconds]
#
# Summary of sequences matching norovirus:
#
#                                      num   num   num
#idx  model      group      subgroup  seqs  pass  fail
#---  ---------  ---------  --------  ----  ----  ----
1     NC_039475  Norovirus  GII          2     2     0
2     NC_039477  Norovirus  GII          2     2     0
3     NC_039476  Norovirus  GII          1     1     0
#---  ---------  ---------  --------  ----  ----  ----
-     *all*      -          -            5     5     0
-     *none*     -          -            0     0     0
#---  ---------  ---------  --------  ----  ----  ----
```
Note that the sampling step and classification step performed in mode
1 are skipped. This makes it slightly more efficient to use `--only`
if you know the library.

If you want to restrict the libraries that can be matched, but not
specify a single one, you can use `--only` with a list of comma
separated library keys, like this: `v-scan.pl --only norovirus,flavi
n5.fa vs-n5-only2`. Alternatively, you can list libraries that you want
`v-scan.pl` to skip (ignore) using the `--skip` option like this:
`v-scan.pl --skip dengue,flavi n5.fa vs-n5-skip`.

---

## `v-scan.pl` command-line options<a name="options"></a>

To get a list of command-line options, execute:

`v-scan.pl -h`

This will output the usage and available command-line options. 
Each option has a short description, but additional information on some
of these options can be found below.
For `v-scan.pl` the available options are split into four different categories, 
each explained in their own subsection below.

In the tables describing options below, `<s>` represents a string,
`<x>` indicates a floating point number and `<n>` represents an
integer. 

### `v-scan.pl` basic options<a name="options-basic"></a>

| ......option.... | explanation | 
|------------------|-------------|
| `-f`             | if `<output directory>` already exists, then using this option will cause it to be overwritten, otherwise the progam exits in error |
| `-m`             | multiple-library mode, allow matches to multiple model libraries, without this option matches to only one library are allowed and the program will exit if matches to multiple libraries are found; with `-m`, output files that combine all libraries are also created, see [here](#combined) |
| `-c <s>`         | use the config file `<s>` instead of the config file in $VADRCONFIGFILE |
| `-v`             | *verbose* mode: all commands will be output to standard output as they are run | 
| `--first`        | specify that if a sequence matches to more than one library, use the first one; by default the higher scoring match is used |
| `--cpu <n>`      | parallelize classification stage across <n> CPU workers, requires `-m`, only impacts the initial classification stage and the [HMM rescan](#clsfb), parallelization of annotation stage can be controlled by adding `--split --cpu <n>` to options strings in the config file |
| `--lone`         | exit if at least one sequence matches to multiple libraries |
| `--origfa`       | do not copy the input fasta file into output directory prior to analysis, use the original |
| `--keep`         | keep [additional `v-annotate.pl` output files](formats.md#annotate-keep) that are normally removed |
| `--noclsfb`      | with `-m`, do not rescan sequences that match no library with HMM-based classification, see [here](#clsfb) |
| `--clsfb_minbit <x>` | with `-m`, set the minimum bit score for a sequence to match a library when rescanning sequences that match no library to `<x>`, default `<x>` is 20, see [here](#clsfb) |

### `v-scan.pl` options for specifying which model libraries to use<a name="options-libraries"></a>
| ..........option.......... | explanation | 
|--------|-------------| 
| `--only <s>`      | only use the model library(ies) with option keys (e.g. `flavi`) listed in the comma separated string `<s>`, all option keys must exist in config file | 
| `--skip <s>`      | do not use the model library(ies) with option keys (e.g. `flavi`) listed in the comma separated string `<s>`,  all option keys must exist in config file | 

### <a name="options-sampling"></a> `v-scan.pl` options related to the random sampling of sequences for determining model library to use (sampling is turned off if `-m` is used or only one option key would be used for annotation, as when only one model library is installed and it backs a single option key)

| ............option............ | explanation | 
|----------------------------|-------------| 
| `--all`              | do not sample, pick model library(ies) based on all sequences (automatically turned on if `-m` used) | 
| `--s_nseq <n>`       | set the number of sequences to sample to `<n>`, default value is `3` |
| `--s_beg`            | sample sequences from the beginning of the sequence file, not randomly |
| `--s_seed <n>`       | set the random number generator seed to `<n>`, default value is `181` |

### `v-scan.pl` options for listing information from the config file or about models and exiting<a name="options-listing"></a>

| ............option............ | explanation | 
|----------------------------|-------------| 
| `--l_all`       | list information about all models, model directories, and options strings in the config file and exit |
| `--l_lib <s>`   | list all information about the model library for options key `<s>` (e.g. `flavi`) in the config file and exit |
| `--l_dir`       | list all model directories in the config file and exit |
| `--l_opt`       | list `v-annotate.pl` options for each option key in the config file and exit |
| `--l_mdl`       | list information about all the models in all libraries in the config file and exit |

---

## Using the list options <a name="listexamples"></a>

The `v-scan.pl` options listed above beginning with `-l` can be
useful for listing information about the config file and the model
libraries listed in the config file. Here are some examples of using
these options when the environment variable `$VADRCONFIGFILE` points
to the default config file in `$VADRINSTALLDIR/default.vadr.config`,
which it should be default after following the [installation
instructions](install.md#top):

---

List the model directories in the config file, for all libraries:

```
v-scan.pl --l_dir
```

```
############################################################
#
# VADR 1.8 (Dec 2026)
#
# config file: /home/nawrocki/vadr-install-dir/default.vadr.config
#
# Model library directory information:
#
#options key  model key  model dir
#-----------  ---------  ---------
dengue        flavi      /home/nawrocki/vadr-install-dir/vadr-models-flavi
hcv           flavi      /home/nawrocki/vadr-install-dir/vadr-models-flavi
zika          "          /home/nawrocki/vadr-install-dir/vadr-models-zika
flavi         "          /home/nawrocki/vadr-install-dir/vadr-models-flavi
norovirus     calici     /home/nawrocki/vadr-install-dir/vadr-models-calici
calici        "          /home/nawrocki/vadr-install-dir/vadr-models-calici
sarscov2      "          /home/nawrocki/vadr-install-dir/vadr-models-sarscov2
corona        "          /home/nawrocki/vadr-install-dir/vadr-models-corona
flu           "          /home/nawrocki/vadr-install-dir/vadr-models-flu
rsv           "          /home/nawrocki/vadr-install-dir/vadr-models-rsv
mpxv          "          /home/nawrocki/vadr-install-dir/vadr-models-mpxv
ebola         "          /home/nawrocki/vadr-install-dir/vadr-models-ebola
hpiv1         "          /home/nawrocki/vadr-install-dir/vadr-models-hpiv/hpiv1 [NOT INSTALLED]
hpiv2         "          /home/nawrocki/vadr-install-dir/vadr-models-hpiv/hpiv2 [NOT INSTALLED]
hpiv3         "          /home/nawrocki/vadr-install-dir/vadr-models-hpiv/hpiv3 [NOT INSTALLED]
hpiv4         "          /home/nawrocki/vadr-install-dir/vadr-models-hpiv/hpiv4 [NOT INSTALLED]
hmpv          "          /home/nawrocki/vadr-install-dir/vadr-models-hmpv/hmpv [NOT INSTALLED]
hsv1          "          /home/nawrocki/vadr-install-dir/vadr-models-hsv/hsv1 [NOT INSTALLED]
hsv2          "          /home/nawrocki/vadr-install-dir/vadr-models-hsv/hsv2 [NOT INSTALLED]
229E          "          /home/nawrocki/vadr-install-dir/vadr-models-hcov/229E [NOT INSTALLED]
NL63          "          /home/nawrocki/vadr-install-dir/vadr-models-hcov/NL63 [NOT INSTALLED]
HKU1          "          /home/nawrocki/vadr-install-dir/vadr-models-hcov/HKU1 [NOT INSTALLED]
OC43          "          /home/nawrocki/vadr-install-dir/vadr-models-hcov/OC43 [NOT INSTALLED]
mev           "          /home/nawrocki/vadr-install-dir/vadr-models-mev/mev [NOT INSTALLED]
muv           "          /home/nawrocki/vadr-install-dir/vadr-models-muv/muv [NOT INSTALLED]
hav           "          /home/nawrocki/vadr-install-dir/vadr-models-hav/hav [NOT INSTALLED]
hrvA          "          /home/nawrocki/vadr-install-dir/vadr-models-hrv/hrvA [NOT INSTALLED]
hrvB          "          /home/nawrocki/vadr-install-dir/vadr-models-hrv/hrvB [NOT INSTALLED]
hrvC          "          /home/nawrocki/vadr-install-dir/vadr-models-hrv/hrvC [NOT INSTALLED]
evA           "          /home/nawrocki/vadr-install-dir/vadr-models-ev/evA [NOT INSTALLED]
evB           "          /home/nawrocki/vadr-install-dir/vadr-models-ev/evB [NOT INSTALLED]
evC           "          /home/nawrocki/vadr-install-dir/vadr-models-ev/evC [NOT INSTALLED]
evD           "          /home/nawrocki/vadr-install-dir/vadr-models-ev/evD [NOT INSTALLED]
#
```

---

List the `v-annotate.pl` options in the config file, for all libraries:

```
v-scan.pl --l_opt
```

```
# Options information:
#
#options key  v-annotate.pl options
#-----------  ---------------------
dengue        --split --cpu 1 --group Dengue --nomisc --noprotid --mkey flavi -r
hcv           --split --cpu 1 -r --mkey flavi --group HCV --ncf drop
zika          --split --cpu 1 -r --nomisc --r_file /home/nawrocki/vadr-install-dir/vadr-models-zika/zika.rpn.fa --nosub --lowsim5ftr 15 --lowsim3ftr 15 --ncf drop
flavi         --split --cpu 1 -r --nomisc --mlist /home/nawrocki/vadr-install-dir/vadr-models-flavi/flavi-no-zika.mlist --ncf drop
norovirus     --split --cpu 1 --group Norovirus --nomisc --noprotid --mkey calici -r
calici        --split --cpu 1 -r --nomisc --ncf drop
sarscov2      --split --cpu 4 -s -r --nomisc --lowsim5seq 6 --lowsim3seq 6 --alt_fail lowscore,insertnn,deletinn --glsearch
corona        --split --cpu 1 -s -r --nomisc --lowsim5seq 6 --lowsim3seq 6 --alt_fail lowscore,insertnn,deletinn --glsearch --ncf drop --mnf_legacy
flu           --split --cpu 2 -r --atgonly --alt_fail extrant5,extrant3 --xnocomp --nomisc --forcegene
rsv           --split --cpu 1 -r --xnocomp --nomisc --ncf drop
mpxv          --split --cpu 1 --glsearch --minimap2 -s -r --nomisc --r_lowsimok --r_lowsimxd 100 --r_lowsimxl 5000 --alt_pass discontn,dupregin --s_overhang 1000 --lowsim5seq 30 --lowsim3seq 30 --ncf drop
ebola         --split --cpu 1 -r --nomisc --ncf drop
hpiv1         --split --cpu 1 -r --nomisc --ncf drop
hpiv2         --split --cpu 1 -r --nomisc --ncf drop
hpiv3         --split --cpu 1 -r --nomisc --ncf drop
hpiv4         --split --cpu 1 -r --nomisc --ncf drop
hmpv          --split --cpu 1 -r --nomisc --ncf drop
hsv1          --split --cpu 1 -r -s --glsearch --nomisc --alt_pass dupregin,discontn,indfstrn,indfstrp --alt_mnf_yes insertnp --r_lowsimok --nmiscftrthr 10 --ncf drop
hsv2          --split --cpu 1 -r -s --glsearch --nomisc --alt_pass dupregin,discontn,indfstrn,indfstrp --alt_mnf_yes insertnp --r_lowsimok --nmiscftrthr 10 --ncf drop
229E          --split --cpu 1 -r -s --glsearch --nomisc --ncf drop
NL63          --split --cpu 1 -r -s --glsearch --nomisc --ncf drop
HKU1          --split --cpu 1 -r -s --glsearch --nomisc --alt_pass discontn --ncf drop
OC43          --split --cpu 1 -r -s --glsearch --nomisc --alt_pass discontn --ncf drop
mev           --split --cpu 1 -r --nomisc --indefclass 0.01 --ncf drop
muv           --split --cpu 1 -r --nomisc --indefclass 0.025 --ncf drop
hav           --split --cpu 1 -r --nomisc --ncf drop
hrvA          --split --cpu 1 -r --nomisc --r_file /home/nawrocki/vadr-install-dir/vadr-models-hrv/hrvA/hrvA.rpn.fa --nn_lowidclass 0.85 --ncf drop
hrvB          --split --cpu 1 -r --nomisc --r_file /home/nawrocki/vadr-install-dir/vadr-models-hrv/hrvB/hrvB.rpn.fa --nn_lowidclass 0.85 --ncf drop
hrvC          --split --cpu 1 -r --nomisc --r_file /home/nawrocki/vadr-install-dir/vadr-models-hrv/hrvC/hrvC.rpn.fa --nn_lowidclass 0.85 --ncf drop
evA           --split --cpu 1 -r --nomisc --r_file /home/nawrocki/vadr-install-dir/vadr-models-ev/evA/evA.rpn.fa --ncf drop
evB           --split --cpu 1 -r --nomisc --r_file /home/nawrocki/vadr-install-dir/vadr-models-ev/evB/evB.rpn.fa --ncf drop
evC           --split --cpu 1 -r --nomisc --r_file /home/nawrocki/vadr-install-dir/vadr-models-ev/evC/evC.rpn.fa --ncf drop
evD           --split --cpu 1 -r --nomisc --r_file /home/nawrocki/vadr-install-dir/vadr-models-ev/evD/evD.rpn.fa --ncf drop
#
```

---

List all models in the model libraries in the config file:

```
v-scan.pl --l_mdl
```
```
# List of models in each library:
#
#idx   model key  options key  model name  length  group            subgroup
#----  ---------  -----------  ----------  ------  ---------------  --------
1.1    zika       "            zika         10808  [from zika.stk]  [from zika.stk]
#----  ---------  -----------  ----------  ------  ---------------  --------
2.1    flavi      dengue       NC_001477    10735  Dengue           1       
2.2    flavi      dengue       NC_001474    10723  Dengue           2       
2.3    flavi      dengue       NC_001475    10707  Dengue           3       
2.4    flavi      dengue       NC_002640    10649  Dengue           4       
2.5    flavi      hcv          NC_004102     9646  HCV              1       
2.6    flavi      hcv          NC_038882     9599  HCV              1       
2.7    flavi      hcv          NC_009823     9711  HCV              2       
2.8    flavi      hcv          NC_009824     9456  HCV              3       
2.9    flavi      hcv          NC_009825     9355  HCV              4       
2.10   flavi      hcv          NC_009826     9343  HCV              5       
2.11   flavi      hcv          NC_009827     9628  HCV              6       
2.12   flavi      hcv          NC_030791     9443  HCV              7       
2.13   flavi      "            NC_040815     8684  -                -       
2.14   flavi      "            NC_040788    10311  -                -       
2.15   flavi      "            NC_040776    10794  -                -       
..snip..
2.153  flavi      "            NC_001837     9550  -                -       
2.154  flavi      "            NC_001710     9392  -                -       
2.155  flavi      "            NC_001461    12573  -                -       
2.156  flavi      "            NC_031327    10588  -                -       
#----  ---------  -----------  ----------  ------  ---------------  --------
3.1    calici     norovirus    NC_001959     7654  Norovirus        GI      
3.2    calici     norovirus    NC_008311     7382  Norovirus        GV      
3.3    calici     norovirus    NC_029645     7313  Norovirus        GIII    
3.4    calici     norovirus    NC_029646     7518  Norovirus        GII     
..snip..
#----  ---------  -----------  ----------  ------  ---------------  --------
4.1    sarscov2   "            NC_045512    29903  Sarbecovirus     SARS-CoV-2
#----  ---------  -----------  ----------  ------  ---------------  --------
5.1    corona     "            NC_045512    29903  Sarbecovirus     SARS-CoV-2
..snip..
6.67   flu        "            CY125947      1426  fluA-seg6        N11     
6.68   flu        "            CY125948      1027  fluA-seg7        -       
6.69   flu        "            CY125949       895  fluA-seg8        -       
6.70   flu        "            ON637239      1686  fluA-seg4        H19     
#----  ---------  -----------  ----------  ------  ---------------  --------
7.1    rsv        "            KY654518     15277  RSV              A       
7.2    rsv        "            MZ516105     15276  RSV              B       
#----  ---------  -----------  ----------  ------  ---------------  --------
8.1    mpxv       "            NC_063383   197209  MPXV             IIb     
8.2    mpxv       "            PP601216    195613  MPXV             Ib      
8.3    mpxv       "            PP601206    196806  MPXV             Ia      
8.4    mpxv       "            PV993193    199364  MPXV             IIa     
#----  ---------  -----------  ----------  ------  ---------------  --------
9.1    ebola      "            NC_014372    18935  Ebola            TaiForest
9.2    ebola      "            KC545396     18939  Ebola            Bundibugyo
9.3    ebola      "            NC_039345    19043  Ebola            Bombali 
9.4    ebola      "            NC_002549    18959  Ebola            Zaire   
9.5    ebola      "            NC_006432    18875  Ebola            Sudan   
9.6    ebola      "            NC_004161    18891  Ebola            Reston  
#----  ---------  -----------  ----------  ------  ---------------  --------
10.-   hpiv1      "            [NOT INSTALLED]  -  -                -       
...
#----  ---------  -----------  ----------  ------  ---------------  --------
30.-   evD        "            [NOT INSTALLED]  -  -                -       
#
# [from <file>]: group/subgroup is assigned to each sequence from its nearest neighbor
# in alignment file <file> in the model directory (see documentation/nn-classification.md)
```
(Lines `10.-` to `30.-` are the 21 third-party Greninger lab libraries in `vadr.config`, which `vadr-install.sh` does not
install; `...` stands for 19 more such lines.)

---

List all information for a particular library/options key:
```
v-scan.pl --l_lib norovirus
```

This will print all the above information (model directory, options,
model information), but only for `norovirus`.

---

List all information for all library/options keys:
```
v-scan.pl --l_all
```

This will print all the above information (model directory, options,
model information), for all libraries.

---

#### Questions, comments or feature requests? Send a mail to eric.nawrocki@nih.gov.


