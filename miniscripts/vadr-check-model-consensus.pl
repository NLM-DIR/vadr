#!/usr/bin/env perl
#
# vadr-check-model-consensus.pl: check (and optionally repair) that a
# VADR model library's consensus sequences agree (brief 26_1117-007,
# ported from a brief 26_1117-003 prototype).
#
# For each model in a model info file, compares:
#
#   1. the CM's consensus sequence (cmemit -c; for a model with no
#      basepairs, cmemit outputs the consensus of the CM's filter HMM)
#   2. the model's sequence in the blastn fasta file (<key>.fa)
#   3. the #=GC RF annotation, gaps removed, of the model's
#      classification alignment, if any (the file named by a
#      group/subgroup value of ':FILE:<file>' in the model info file)
#
# 2 and 3 should equal 1. When a CM is built with cmbuild --hand, the
# RF letters designate which columns are consensus columns and nothing
# else: they do not affect any CM parameter, and cmbuild (including
# cmbuild -O) writes them back out unchanged. So if a curator edits the
# RF letters (e.g. to turn insert columns into consensus columns) the
# RF, the fasta file and the CM's consensus can silently disagree.
#
# Each position that differs is classified as:
#   letter:   different nucleotides (or other characters)
#   x:        an 'x' placeholder (RF annotation can designate consensus
#             columns with 'x' instead of a nucleotide)
#   case:     same nucleotide, different case only (e.g. 'a' vs 'A')
#   alphabet: 'T' vs 'U' (possibly with a case difference too)
# Any difference makes a model INCONSISTENT (exit status 1): the RF
# annotation and fasta sequence must be the CM consensus exactly, in
# the RNA alphabet ('U', not 'T') and with the consensus's case
# (lowercase at low-information positions). The categories only help
# to read the report. Models built by v-build.pl from a single GenBank
# sequence, whose <key>.fa is that sequence in uppercase DNA, do not
# follow this convention and are reported as inconsistent.
#
# A classification alignment must also have #=GS GP annotation for
# every sequence if the model info file reads group from it, and #=GS
# SG annotation for every sequence if it reads subgroup from it;
# otherwise the model is INCONSISTENT.
#
# The CM consensus is computed from the CM file itself: cmemit reads a
# CM from its cmpress'd binary files (<cm>.i1m etc.) when they exist,
# so a CM file replaced without re-running cmpress would otherwise be
# checked as the old model. If pressed files exist and give a different
# consensus than the CM file, the model is INCONSISTENT (the pressed
# files are out of date, and VADR programs would use the old model).
#
# With --fix <dir>, corrected copies of the fasta file and of each
# classification alignment with a difference are written to <dir>;
# the input files are never modified.
#
use strict;
use warnings;
use Getopt::Long;
use Cwd qw(abs_path);
use File::Temp qw(tempdir);
require "sqp_utils.pm";
require "sqp_ofile.pm";
require "vadr.pm";

my $usage;
$usage  = "vadr-check-model-consensus.pl: check that a VADR model library's CM consensus,\n";
$usage .= "fasta file and classification alignment RF annotation agree\n\n";
$usage .= "Usage:\n";
$usage .= "  vadr-check-model-consensus.pl [OPTIONS] <model dir> <model key>\n\n";
$usage .= "  For each model in <model dir>/<model key>.minfo, compares the consensus sequence of\n";
$usage .= "  <model key>.cm (cmemit -c) with the model's sequence in <model key>.fa and with the\n";
$usage .= "  gapless #=GC RF annotation of its classification alignment (group/subgroup ':FILE:'\n";
$usage .= "  in the model info file), if any. Differences are reported as letter, 'x' placeholder,\n";
$usage .= "  case-only, or T/U-only (alphabet) differences. Also requires #=GS GP (group) and SG\n";
$usage .= "  (subgroup) annotation for every sequence of a classification alignment that the model\n";
$usage .= "  info file reads group and subgroup from. The CM consensus is computed from the CM file\n";
$usage .= "  itself, not from its cmpress'd files (<cm>.i1m etc.); if those exist and give a\n";
$usage .= "  different consensus, they are out of date and the model is reported as inconsistent.\n\n";
$usage .= "  Exit status: 0 if all agree exactly, 1 if there are any differences (including case\n";
$usage .= "               and T/U), missing GP/SG annotation or out-of-date pressed CM files,\n";
$usage .= "               2 on an error\n\n";
$usage .= "  OPTIONS:\n";
$usage .= "    -m <f>       : use CM file <f> instead of <model dir>/<model key>.cm\n";
$usage .= "    -i <f>       : use model info file <f> instead of <model dir>/<model key>.minfo\n";
$usage .= "    -n <f>       : use fasta file <f> instead of <model dir>/<model key>.fa\n";
$usage .= "    --stk <f>    : also check the RF annotation of alignment <f>; only for a model info\n";
$usage .= "                   file with one model (e.g. the alignment a CM was built from)\n";
$usage .= "    --fix <d>    : write corrected copies of the fasta file and alignment(s) with\n";
$usage .= "                   differences to directory <d>, using the CM consensus (created if\n";
$usage .= "                   needed; must not be an input directory)\n";
$usage .= "    --tsv <f>    : also write a tab-delimited table of results to <f>\n";
$usage .= "    --maxpos <n> : list at most <n> differing positions per category [10]\n";

my $opt_m      = undef;
my $opt_i      = undef;
my $opt_n      = undef;
my $opt_stk    = undef;
my $opt_fix    = undef;
my $opt_tsv    = undef;
my $opt_maxpos = 10;
&GetOptions("m=s"      => \$opt_m,
            "i=s"      => \$opt_i,
            "n=s"      => \$opt_n,
            "stk=s"    => \$opt_stk,
            "fix=s"    => \$opt_fix,
            "tsv=s"    => \$opt_tsv,
            "maxpos=i" => \$opt_maxpos) || die $usage;
if(scalar(@ARGV) != 2) { die $usage; }
my ($mdl_dir, $mdl_key) = @ARGV;

my $cm_file    = (defined $opt_m) ? $opt_m : $mdl_dir . "/" . $mdl_key . ".cm";
my $minfo_file = (defined $opt_i) ? $opt_i : $mdl_dir . "/" . $mdl_key . ".minfo";
my $fa_file    = (defined $opt_n) ? $opt_n : $mdl_dir . "/" . $mdl_key . ".fa";
foreach my $f ($cm_file, $minfo_file, $fa_file, $opt_stk) {
  if((defined $f) && (! -s $f)) { error_exit("file $f does not exist or is empty"); }
}

my %execs_H = ("cmemit" => utl_DirEnvVarValid("VADRINFERNALDIR") . "/cmemit");
utl_ExecHValidate(\%execs_H, undef);

# read the model info file; only MODEL lines are needed, but the parser validates all lines
my @mdl_info_AH  = ();
my %ftr_info_HAH = ();
vdr_ModelInfoFileParse($minfo_file, ["name", "length"], [], \@mdl_info_AH, \%ftr_info_HAH, undef);
my $nmdl = scalar(@mdl_info_AH);
if((defined $opt_stk) && ($nmdl != 1)) { error_exit("--stk requires a model info file with exactly one model, $minfo_file has $nmdl"); }

# the three sequences for each model
my %cm_cons_H = cm_consensus($execs_H{"cmemit"}, $cm_file, 1);
# consensus from the cmpress'd files, if any, which cmemit and the VADR programs read instead of $cm_file
my %press_cons_H = ();
my @press_file_A = grep { -e $_ } map { $cm_file . ".i1" . $_ } ("m", "i", "f", "p");
if(scalar(@press_file_A) > 0) { %press_cons_H = cm_consensus($execs_H{"cmemit"}, $cm_file, 0); }
my $nmdl_stale = 0;
my %fa_H      = read_fasta($fa_file);
my %aln_H     = (); # alignment file => parsed alignment (see read_stockholm())

my @res_AH = (); # one hash per comparison: model, what, file, length, cmlen, nletter, ncase, nalpha, status, positions
my @note_A = ();
my $nfail  = 0;
my $nwarn  = 0;
printf("# %-24s %s\n", "CM file:",              basename($cm_file));
printf("# %-24s %s\n", "model info file:",      basename($minfo_file));
printf("# %-24s %s\n", "fasta file:",           basename($fa_file));
printf("# %-24s %s\n", "number of models:",     $nmdl);
for(my $m = 0; $m < $nmdl; $m++) {
  my $name = $mdl_info_AH[$m]{"name"};
  my $mlen = $mdl_info_AH[$m]{"length"};
  printf("#\n# model %s\n", $name);
  if(! defined $cm_cons_H{$name}) { error_exit("model $name is in $minfo_file but not in $cm_file"); }
  my $cm_cons = $cm_cons_H{$name};
  printf("  %-36s %5d positions\n", "CM consensus (cmemit -c)", length($cm_cons));
  if($mlen != length($cm_cons)) {
    printf("  ERROR: model info file length (%d) differs from CM consensus length (%d)\n", $mlen, length($cm_cons));
    push(@res_AH, { "model" => $name, "what" => "minfo-length", "file" => basename($minfo_file), "length" => $mlen, "cmlen" => length($cm_cons), "status" => "INCONSISTENT" });
    $nfail++;
  }
  if((scalar(@press_file_A) > 0) && ((! defined $press_cons_H{$name}) || ($press_cons_H{$name} ne $cm_cons))) {
    printf("  ERROR: the cmpress'd files of %s give a different consensus, they are out of date (run cmpress -F)\n", basename($cm_file));
    push(@res_AH, { "model" => $name, "what" => "cmpress", "file" => basename($cm_file), "cmlen" => length($cm_cons), "status" => "INCONSISTENT" });
    $nfail++;
    $nmdl_stale++;
  }

  # fasta file
  my $fa_seq = (defined $fa_H{$name}) ? $fa_H{$name}{"seq"} : undef;
  compare_and_report($name, "fasta", basename($fa_file) . " sequence " . $name, $fa_seq, $cm_cons, \@res_AH, \$nfail, \$nwarn);

  # classification alignment(s)
  my @aln_file_A = ();
  foreach my $grp_key ("group", "subgroup") {
    my $aln = (defined $mdl_info_AH[$m]{$grp_key}) ? vdr_ModelInfoCheckForFileKey($mdl_info_AH[$m]{$grp_key}) : undef;
    if((defined $aln) && (! grep { $_ eq $mdl_dir . "/" . $aln } @aln_file_A)) {
      push(@aln_file_A, $mdl_dir . "/" . $aln);
    }
  }
  if(scalar(@aln_file_A) == 0) {
    printf("  %-36s not checked: no ':FILE:' group/subgroup in the model info file\n", "classification alignment RF");
  }
  if(defined $opt_stk) { push(@aln_file_A, $opt_stk); }
  foreach my $aln_file (@aln_file_A) {
    if(! -s $aln_file) { error_exit("alignment file $aln_file for model $name does not exist or is empty"); }
    if(! defined $aln_H{$aln_file}) { $aln_H{$aln_file} = read_stockholm($aln_file); }
    my $aln_HR = $aln_H{$aln_file};
    my $rf = undef;
    if(scalar(@{$aln_HR->{"rf_idx_A"}}) == 0) {
      printf("  ERROR: %s has no #=GC RF annotation\n", basename($aln_file));
    }
    else {
      $rf = $aln_HR->{"rf"};
      $rf =~ s/[\.\-\_\~]//g;
    }
    compare_and_report($name, "rf", basename($aln_file) . " RF", $rf, $cm_cons, \@res_AH, \$nfail, \$nwarn);
    $res_AH[-1]{"aln_file"} = $aln_file;
    if($aln_HR->{"nextra"} > 0) {
      printf("  NOTE: %s has %d more alignment(s) after the first, only the first was checked\n", basename($aln_file), $aln_HR->{"nextra"});
    }
    # group/subgroup annotation that v-annotate.pl reads from a classification alignment
    if($aln_file ne (defined $opt_stk ? $opt_stk : "")) {
      foreach my $pair (["group", "GP"], ["subgroup", "SG"]) {
        my ($grp_key, $tag) = @{$pair};
        if((defined $mdl_info_AH[$m]{$grp_key}) && (defined vdr_ModelInfoCheckForFileKey($mdl_info_AH[$m]{$grp_key}))) {
          my $nseq = scalar(@{$aln_HR->{"seq_A"}});
          my @no_A = grep { ! defined $aln_HR->{"gs_HH"}{$_}{$tag} } @{$aln_HR->{"seq_A"}};
          if(scalar(@no_A) > 0) {
            printf("  ERROR: %d of %d sequences in %s have no #=GS %s annotation (%s is read from it): %s\n",
                   scalar(@no_A), $nseq, basename($aln_file), $tag, $grp_key, join(" ", @no_A[0..((scalar(@no_A) < $opt_maxpos) ? $#no_A : $opt_maxpos-1)]) . ((scalar(@no_A) > $opt_maxpos) ? " ..." : ""));
            push(@res_AH, { "model" => $name, "what" => "gs-" . $tag, "file" => basename($aln_file), "length" => $nseq,
                            "status" => "INCONSISTENT", "positions" => join(",", @no_A) });
            $nfail++;
          }
        }
      }
      if((! defined $aln_HR->{"gf_H"}{"VADR-classification-rf-start-pos"}) && (! defined $aln_HR->{"gf_H"}{"VADR-classification-rf-stop-pos"})) {
        printf("  NOTE: %s has no #=GF VADR-classification-rf-{start,stop}-pos lines, classification uses all positions\n", basename($aln_file));
      }
    }
  }
}

# summary
my $nmdl_fail = scalar(keys %{{ map { $_->{"model"} => 1 } grep { $_->{"status"} eq "INCONSISTENT" } @res_AH }});
printf("#\n");
if($nfail > 0) {
  printf("INCONSISTENT: %d of %d model(s) have differences or missing #=GS GP/SG annotation\n", $nmdl_fail, $nmdl);
  if($nmdl_stale > 0) {
    printf("  (%d of %d model(s) differ in the out-of-date cmpress'd files of %s: run cmpress -F %s)\n", $nmdl_stale, $nmdl, basename($cm_file), basename($cm_file));
  }
}
else {
  printf("CONSISTENT: all %d model(s) identical\n", $nmdl);
}

if(defined $opt_tsv) { write_tsv($opt_tsv, \@res_AH); }
if(defined $opt_fix) { fix($opt_fix, \@res_AH, \%fa_H, \%aln_H, \%cm_cons_H); }

exit(($nfail > 0) ? 1 : 0);

#################################################################
# Subroutine:  compare_and_report()
# Incept:      EPN, Tue Dec  1 2026 (w/Claude)
#
# Purpose:     Compare one sequence to a CM consensus, print a report
#              line (and differing positions), and store the result.
#
# Arguments:
#   $name:      model name
#   $what:      "fasta" or "rf"
#   $desc:      description for the report
#   $seq:       sequence to compare, undef if it was not found
#   $cm_cons:   CM consensus
#   $res_AHR:   REF to array of result hashes, added to here
#   $nfail_R:   REF to number of inconsistent comparisons, updated here
#   $nwarn_R:   REF to number of warnings, updated here
#
# Returns:     void
#
#################################################################
sub compare_and_report {
  my ($name, $what, $desc, $seq, $cm_cons, $res_AHR, $nfail_R, $nwarn_R) = @_;

  my %res_H = ("model" => $name, "what" => $what, "file" => ($desc =~ m/^(\S+)/)[0], "cmlen" => length($cm_cons),
               "length" => (defined $seq) ? length($seq) : "-", "nletter" => "-", "nx" => "-", "ncase" => "-",
               "nalpha" => "-", "positions" => "-");
  if(! defined $seq) {
    printf("  %-36s NOT FOUND\n", $desc);
    $res_H{"status"} = "INCONSISTENT";
  }
  elsif(length($seq) != length($cm_cons)) {
    printf("  %-36s %5d positions, LENGTH DIFFERS from CM consensus\n", $desc, length($seq));
    $res_H{"status"} = "INCONSISTENT";
  }
  else {
    my ($letter_AR, $x_AR, $case_AR, $alpha_AR) = diff_positions($seq, $cm_cons);
    my ($nletter, $nx, $ncase, $nalpha) = (scalar(@{$letter_AR}), scalar(@{$x_AR}), scalar(@{$case_AR}), scalar(@{$alpha_AR}));
    my $ndiff = $nletter + $nx + $ncase + $nalpha;
    @res_H{"nletter", "nx", "ncase", "nalpha"} = ($nletter, $nx, $ncase, $nalpha);
    $res_H{"positions"} = ($ndiff == 0) ? "-" : join(",", map { pos_str($_, $seq, $cm_cons) } sort { $a <=> $b } (@{$letter_AR}, @{$x_AR}, @{$case_AR}, @{$alpha_AR}));
    if($ndiff == 0) {
      printf("  %-36s %5d positions, identical\n", $desc, length($seq));
      $res_H{"status"} = "IDENTICAL";
    }
    else {
      printf("  %-36s %5d positions, differs at %d: %d letter, %d x, %d case-only, %d T/U\n", $desc, length($seq), $ndiff, $nletter, $nx, $ncase, $nalpha);
      foreach my $pair (["letter", $letter_AR], ["x", $x_AR], ["case-only", $case_AR], ["T/U", $alpha_AR]) {
        my ($label, $AR) = @{$pair};
        if(scalar(@{$AR}) > 0) {
          my $n = scalar(@{$AR});
          my @show_A = @{$AR}[0..((($n < $opt_maxpos) ? $n : $opt_maxpos) - 1)];
          printf("    %-10s %s%s\n", $label . ":", join(" ", map { pos_str($_, $seq, $cm_cons) } @show_A), ($n > scalar(@show_A)) ? " ..." : "");
        }
      }
      $res_H{"status"} = "INCONSISTENT";
    }
  }
  if($res_H{"status"} eq "INCONSISTENT") { ${$nfail_R}++; }
  push(@{$res_AHR}, \%res_H);
  return;
}

#################################################################
# Subroutine:  diff_positions()
# Incept:      EPN, Tue Dec  1 2026 (w/Claude)
#
# Purpose:     Classify the differing positions of two equal-length
#              sequences as letter, x (an 'x' or 'X' placeholder in
#              $seq, as in #=GC RF annotation that designates
#              consensus columns without giving their letters),
#              case-only, or T/U (alphabet).
#
# Arguments:
#   $seq:      sequence
#   $cons:     consensus
#
# Returns:     four array refs of 1-based positions: letter, x, case-only, T/U
#
#################################################################
sub diff_positions {
  my ($seq, $cons) = @_;
  my @letter_A = ();
  my @x_A      = ();
  my @case_A   = ();
  my @alpha_A  = ();
  my $len = length($seq);
  for(my $i = 0; $i < $len; $i++) {
    my $x = substr($seq,  $i, 1);
    my $y = substr($cons, $i, 1);
    if($x ne $y) {
      if   (uc($x) eq uc($y))                 { push(@case_A,   $i+1); }
      elsif(uc($x) eq "X")                    { push(@x_A,      $i+1); }
      elsif(dna_uc($x) eq dna_uc($y))         { push(@alpha_A,  $i+1); }
      else                                    { push(@letter_A, $i+1); }
    }
  }
  return (\@letter_A, \@x_A, \@case_A, \@alpha_A);
}

#################################################################
# Subroutine:  cm_consensus()
# Incept:      EPN, Tue Dec  1 2026 (w/Claude)
#
# Purpose:     Return the CM consensus sequence of each model in a CM
#              file, from cmemit -c. For a model with no basepairs
#              this is the consensus of the CM's filter HMM, which can
#              differ in a few letters from the CM's own consensus
#              (cmemit -c --nohmmonly); it is used because model
#              libraries built from alignments have used it for
#              <key>.fa.
#
#              cmemit reads the CM from the cmpress'd files
#              (<cm_file>.i1m etc.) instead of <cm_file> when they
#              exist. With $no_press, cmemit is run on a symbolic link
#              to <cm_file> in a temporary directory, which has no
#              pressed files, so the consensus is that of <cm_file>
#              itself even if its pressed files are out of date.
#
# Arguments:
#   $cmemit:   path to cmemit
#   $cm_file:  CM file
#   $no_press: '1' to ignore pressed files of $cm_file
#
# Returns:     hash: model name => consensus
#
#################################################################
sub cm_consensus {
  my ($cmemit, $cm_file, $no_press) = @_;
  my %cons_H = ();
  my $emit_file = $cm_file;
  if($no_press) {
    my $tmp_dir = tempdir("vadr-check-model-consensus.XXXXXX", TMPDIR => 1, CLEANUP => 1);
    $emit_file = $tmp_dir . "/" . basename($cm_file);
    symlink(abs_path($cm_file), $emit_file) || error_exit("unable to create symbolic link $emit_file to $cm_file");
  }
  my $cmd = "$cmemit -c $emit_file";
  open(my $cm_FH, "-|", $cmd) || error_exit("unable to run $cmd");
  my $name = undef;
  while(my $line = <$cm_FH>) {
    chomp $line;
    if($line =~ m/^\>(\S+)/) {
      $name = $1;
      $name =~ s/\-(cm|hmm)consensus$//;
      if(defined $cons_H{$name}) { error_exit("model $name occurs twice in $cm_file"); }
      $cons_H{$name} = "";
    }
    elsif(defined $name) { $cons_H{$name} .= $line; }
  }
  close($cm_FH);
  if($? != 0) { error_exit("cmemit failed, the command was:\n$cmd"); }
  return %cons_H;
}

#################################################################
# Subroutine:  read_fasta()
# Incept:      EPN, Tue Dec  1 2026 (w/Claude)
#
# Purpose:     Read a fasta file, keeping each record's lines so that
#              unchanged records can be written back byte for byte.
#
# Arguments:
#   $fa_file:  fasta file
#
# Returns:     hash: name => {"seq", "lines_A", "width", "order"}
#
#################################################################
sub read_fasta {
  my ($fa_file) = @_;
  my %fa_H = ();
  my $name = undef;
  my $order = 0;
  open(my $fa_FH, "<", $fa_file) || error_exit("unable to open $fa_file");
  while(my $line = <$fa_FH>) {
    if($line =~ m/^\>(\S+)/) {
      $name = $1;
      if(defined $fa_H{$name}) { error_exit("sequence $name occurs twice in $fa_file"); }
      %{$fa_H{$name}} = ("seq" => "", "lines_A" => [ $line ], "width" => undef, "order" => $order++);
    }
    elsif(defined $name) {
      push(@{$fa_H{$name}{"lines_A"}}, $line);
      (my $s = $line) =~ s/\s+//g;
      if((! defined $fa_H{$name}{"width"}) && ($s ne "")) { $fa_H{$name}{"width"} = length($s); }
      $fa_H{$name}{"seq"} .= $s;
    }
  }
  close($fa_FH);
  return %fa_H;
}

#################################################################
# Subroutine:  read_stockholm()
# Incept:      EPN, Tue Dec  1 2026 (w/Claude)
#
# Purpose:     Read the first alignment of a Stockholm file (the
#              one v-annotate.pl reads), in one or more blocks,
#              keeping every line so a corrected copy can differ only
#              in its #=GC RF lines.
#
# Arguments:
#   $stk_file:  Stockholm file
#
# Returns:     hash ref: "lines_A" (all lines of the file), "rf_idx_A"
#              (indices of the first alignment's #=GC RF lines), "rf"
#              (concatenated RF), "seq_A" (sequence names), "gs_HH"
#              (name => tag => value), "gf_H" (tag => value), "nextra"
#              (number of further alignments in the file)
#
#################################################################
sub read_stockholm {
  my ($stk_file) = @_;
  my %aln_H = ("lines_A" => [], "rf_idx_A" => [], "rf" => "", "seq_A" => [], "gs_HH" => {}, "gf_H" => {}, "nextra" => 0);
  my %seen_H = ();
  my $in_first = 1;
  open(my $stk_FH, "<", $stk_file) || error_exit("unable to open $stk_file");
  while(my $line = <$stk_FH>) {
    push(@{$aln_H{"lines_A"}}, $line);
    if(! $in_first) {
      if($line =~ m/^\/\//) { $aln_H{"nextra"}++; }
      next;
    }
    if($line =~ m/^\/\//) { $in_first = 0; }
    elsif($line =~ m/^\#\=GC\s+RF\s+(\S+)\s*$/) {
      push(@{$aln_H{"rf_idx_A"}}, scalar(@{$aln_H{"lines_A"}}) - 1);
      $aln_H{"rf"} .= $1;
    }
    elsif($line =~ m/^\#\=GS\s+(\S+)\s+(\S+)\s+(.*?)\s*$/) { $aln_H{"gs_HH"}{$1}{$2} = $3; }
    elsif($line =~ m/^\#\=GF\s+(\S+)\s+(.*?)\s*$/)         { $aln_H{"gf_H"}{$1} = $2; }
    elsif($line =~ m/^([^\#\s]\S*)\s+\S+\s*$/) {
      if(! defined $seen_H{$1}) { push(@{$aln_H{"seq_A"}}, $1); $seen_H{$1} = 1; }
    }
  }
  close($stk_FH);
  return \%aln_H;
}

#################################################################
# Subroutine:  fix()
# Incept:      EPN, Tue Dec  1 2026 (w/Claude)
#
# Purpose:     Write corrected copies of the fasta file and of each
#              alignment whose sequence/RF differs from the CM
#              consensus to directory $out_dir. A corrected sequence
#              is the CM consensus exactly.
#              Fasta records and alignment lines that are not
#              corrected are written byte for byte as they were read;
#              RF gap characters are kept, so columns do not change.
#
# Arguments:
#   $out_dir:      output directory
#   $res_AHR:      REF to array of result hashes
#   $fa_HR:        REF to fasta hash from read_fasta()
#   $aln_HHR:      REF to hash of alignments from read_stockholm()
#   $cm_cons_HR:   REF to hash of CM consensus sequences
#
# Returns:     void
#
#################################################################
sub fix {
  my ($out_dir, $res_AHR, $fa_HR, $aln_HHR, $cm_cons_HR) = @_;

  if(! -d $out_dir) { mkdir($out_dir) || error_exit("unable to create directory $out_dir"); }
  my $abs_out_dir = abs_path($out_dir);
  foreach my $in_file ($cm_file, $minfo_file, $fa_file, keys %{$aln_HHR}) {
    if(abs_path(dirname($in_file)) eq $abs_out_dir) { error_exit("--fix directory $out_dir contains input file $in_file, use a different directory"); }
  }

  my @fixable_A = grep { (defined $_->{"nletter"}) && ($_->{"nletter"} ne "-") &&
                         ($_->{"nletter"} + $_->{"nx"} + $_->{"ncase"} + $_->{"nalpha"} > 0) } @{$res_AHR};
  my @unfixable_A = grep { ($_->{"status"} eq "INCONSISTENT") && (($_->{"nletter"} // "-") eq "-") } @{$res_AHR};
  printf("#\n");
  foreach my $res_HR (@unfixable_A) {
    if($res_HR->{"what"} =~ m/^gs\-(\S+)$/) {
      printf("# --fix: cannot fix model %s %s: #=GS %s annotation must be added by hand\n", $res_HR->{"model"}, $res_HR->{"file"}, $1);
    }
    else {
      printf("# --fix: cannot fix model %s %s (%s): not found or length differs\n", $res_HR->{"model"}, $res_HR->{"what"}, $res_HR->{"file"});
    }
  }
  if(scalar(@fixable_A) == 0) {
    printf("# --fix: nothing to correct, no files written\n");
    return;
  }

  # fasta file
  my %fix_fa_H = map { $_->{"model"} => 1 } grep { $_->{"what"} eq "fasta" } @fixable_A;
  my @written_A = ();
  if(scalar(keys %fix_fa_H) > 0) {
    my $out_fa = $out_dir . "/" . basename($fa_file);
    open(my $out_FH, ">", $out_fa) || error_exit("unable to open $out_fa for writing");
    foreach my $name (sort { $fa_HR->{$a}{"order"} <=> $fa_HR->{$b}{"order"} } keys %{$fa_HR}) {
      if(! defined $fix_fa_H{$name}) { print $out_FH @{$fa_HR->{$name}{"lines_A"}}; next; }
      my $new = $cm_cons_HR->{$name};
      my $width = (defined $fa_HR->{$name}{"width"}) ? $fa_HR->{$name}{"width"} : 60;
      print $out_FH $fa_HR->{$name}{"lines_A"}[0];
      for(my $i = 0; $i < length($new); $i += $width) { print $out_FH substr($new, $i, $width) . "\n"; }
    }
    close($out_FH);
    push(@written_A, $out_fa);
    printf("# --fix: wrote %s (corrected sequence(s): %s)\n", $out_fa, join(", ", sort keys %fix_fa_H));
  }

  # alignments
  foreach my $res_HR (grep { $_->{"what"} eq "rf" } @fixable_A) {
    my $aln_file = $res_HR->{"aln_file"};
    my $aln_HR   = $aln_HHR->{$aln_file};
    my $old_rf   = $aln_HR->{"rf"};
    (my $old_nogap = $old_rf) =~ s/[\.\-\_\~]//g;
    my $new_nogap = $cm_cons_HR->{$res_HR->{"model"}};
    my $new_rf = "";
    my $ci = 0;
    for(my $i = 0; $i < length($old_rf); $i++) {
      my $c = substr($old_rf, $i, 1);
      $new_rf .= ($c =~ m/[\.\-\_\~]/) ? $c : substr($new_nogap, $ci++, 1);
    }
    my @lines_A = @{$aln_HR->{"lines_A"}};
    my $off = 0;
    foreach my $idx (@{$aln_HR->{"rf_idx_A"}}) {
      $lines_A[$idx] =~ m/^(\#\=GC\s+RF\s+)(\S+)(\s*)$/s;
      my ($prefix, $chunk, $suffix) = ($1, $2, $3);
      $lines_A[$idx] = $prefix . substr($new_rf, $off, length($chunk)) . $suffix;
      $off += length($chunk);
    }
    my $out_stk = $out_dir . "/" . basename($aln_file);
    open(my $out_FH, ">", $out_stk) || error_exit("unable to open $out_stk for writing");
    print $out_FH @lines_A;
    close($out_FH);
    push(@written_A, $out_stk);
    printf("# --fix: wrote %s (corrected RF for model %s)\n", $out_stk, $res_HR->{"model"});
  }

  printf("# --fix: input files were not changed. To use the corrected files:\n");
  printf("#   - check them, then copy them into the model directory\n");
  if(grep { $_->{"what"} eq "rf" } @fixable_A) {
    printf("#   - if the CM was built from a corrected alignment, rebuild it from the corrected\n");
    printf("#     alignment with the same cmbuild options (the CM's annotation lines record the\n");
    printf("#     old RF letters; its parameters do not change), then cmpress the new CM\n");
  }
  if(scalar(keys %fix_fa_H) > 0) {
    printf("#   - regenerate the blastn database and index of the fasta file:\n");
    printf("#       makeblastdb -in %s -dbtype nucl\n", basename($fa_file));
    printf("#       esl-sfetch --index %s\n", basename($fa_file));
  }
  return;
}

#################################################################
# Subroutine:  write_tsv()
# Incept:      EPN, Tue Dec  1 2026 (w/Claude)
#
# Purpose:     Write the results table, one line per comparison.
#
# Arguments:
#   $tsv_file:   output file
#   $res_AHR:    REF to array of result hashes
#
# Returns:     void
#
#################################################################
sub write_tsv {
  my ($tsv_file, $res_AHR) = @_;
  my @col_A = ("model", "what", "file", "length", "cmlen", "nletter", "nx", "ncase", "nalpha", "status", "positions");
  open(my $out_FH, ">", $tsv_file) || error_exit("unable to open $tsv_file for writing");
  print $out_FH "#" . join("\t", @col_A) . "\n";
  foreach my $res_HR (@{$res_AHR}) {
    print $out_FH join("\t", map { (defined $res_HR->{$_}) ? $res_HR->{$_} : "-" } @col_A) . "\n";
  }
  close($out_FH);
  return;
}

#################################################################
# small helpers
#################################################################
sub dna_uc   { my ($c) = @_; $c = uc($c); $c =~ tr/U/T/; return $c; }
sub pos_str  { my ($i, $seq, $cons) = @_; return sprintf("%d:%s>%s", $i, substr($seq, $i-1, 1), substr($cons, $i-1, 1)); }
sub basename { my ($f) = @_; $f =~ s/^.*\///; return $f; }
sub dirname  { my ($f) = @_; return ($f =~ m/^(.*)\//) ? (($1 eq "") ? "/" : $1) : "."; }
sub error_exit {
  my ($msg) = @_;
  print STDERR "ERROR: $msg\n";
  exit 2;
}
