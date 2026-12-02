use strict;
use warnings FATAL => 'all';
use Test::More tests => 20;

# GitHub issue #88: alternative_ftr_set_subn values that match neither
# valid form ("<set>.<n>" or a feature index), e.g. values that contain
# whitespace, used to be silently accepted. They were then used as
# (nonexistent) feature indices, so the feature with the bad value always
# won its alternative_ftr_set. Now v-annotate.pl should exit with an error.

# make sure the VADRINSTALLDIR, VADRSCRIPTSDIR and VADRMODELDIR env variables are set
my $env_ok = exists $ENV{"VADRINSTALLDIR"} ? 1 : 0;
is($env_ok, 1, "VADRINSTALLDIR env variable set");

$env_ok = exists $ENV{"VADRSCRIPTSDIR"} ? 1 : 0;
is($env_ok, 1, "VADRSCRIPTSDIR env variable set");

$env_ok = exists $ENV{"VADRMODELDIR"} ? 1 : 0;
is($env_ok, 1, "VADRMODELDIR env variable set");

# create one .minfo file per test from entoy100a.af3subn.minfo,
# replacing the first alternative_ftr_set_subn value ("1") with a test value
my $orig_minfo = $ENV{"VADRSCRIPTSDIR"} . "/testfiles/models/entoy100a.af3subn.minfo";
open(IN, $orig_minfo) || die "ERROR unable to open $orig_minfo";
my @orig_lines_A = <IN>;
close(IN);

my @val_A     = ();
my @desc_A    = ();
my @opts_A    = ();
my @fail_A    = ();

# valid values, should pass
push(@val_A, "1");               push(@desc_A, "feature index");                            push(@opts_A, "");                   push(@fail_A, 0);
push(@val_A, "one(cds).1");      push(@desc_A, "set.index");                                push(@opts_A, "");                   push(@fail_A, 0);
# invalid values, should fail
push(@val_A, "one(cds). 1");     push(@desc_A, "set.index with space after period");        push(@opts_A, "");                   push(@fail_A, 1);
push(@val_A, "one(cds) .1");     push(@desc_A, "set.index with space before period");       push(@opts_A, "");                   push(@fail_A, 1);
push(@val_A, " 1");              push(@desc_A, "feature index with leading space");         push(@opts_A, "");                   push(@fail_A, 1);
push(@val_A, "1 ");              push(@desc_A, "feature index with trailing space");        push(@opts_A, "");                   push(@fail_A, 1);
push(@val_A, "foo");             push(@desc_A, "neither set.index nor feature index");      push(@opts_A, "");                   push(@fail_A, 1);
# invalid value, but ignored with --ignore_afsetsubn, should pass
push(@val_A, "one(cds). 1");     push(@desc_A, "invalid value with --ignore_afsetsubn");    push(@opts_A, "--ignore_afsetsubn"); push(@fail_A, 0);

my $ncmd = scalar(@val_A);
my @rmdir_A = ();
my @rmfile_A = ();
for(my $i = 0; $i < $ncmd; $i++) {
  my $out_root = "va-entoy100a-iss88-" . ($i+1);
  my $minfo    = $out_root . ".minfo";
  my $errfile  = $out_root . ".err";
  my $nreplaced = 0;
  open(OUT, ">", $minfo) || die "ERROR unable to open $minfo for writing";
  foreach my $line (@orig_lines_A) {
    my $new_line = $line;
    if(($nreplaced == 0) && ($new_line =~ s/alternative_ftr_set_subn\:\"1\"/alternative_ftr_set_subn\:\"$val_A[$i]\"/)) {
      $nreplaced++;
    }
    print OUT $new_line;
  }
  close(OUT);
  if($nreplaced != 1) { die "ERROR did not replace alternative_ftr_set_subn value in $minfo"; }

  my $cmd = "\$VADRSCRIPTSDIR/v-annotate.pl $opts_A[$i] -f --alicheck --minpvlen 3 --pv_skip -m \$VADRSCRIPTSDIR/testfiles/models/entoy100a.cm -i $minfo \$VADRSCRIPTSDIR/testfiles/entoy100a-af3.fa $out_root > /dev/null 2> $errfile";
  my $retval = system($cmd);
  if($retval != 0) { $retval = 1; }
  is($retval, $fail_A[$i], sprintf("%s (\"%s\"): expected %s", $desc_A[$i], $val_A[$i], ($fail_A[$i] ? "fail" : "return code 0 (pass)")));
  my $errmsg = `cat $errfile`;
  my $errmatch = ($errmsg =~ /ftr_idx\: 0 \(gene one, coords\: 11\.\.31\:\+\), invalid value \"\Q$val_A[$i]\E\"/) ? 1 : 0;
  is($errmatch, $fail_A[$i], sprintf("%s (\"%s\"): error message %s", $desc_A[$i], $val_A[$i], ($fail_A[$i] ? "as expected" : "absent as expected")));

  push(@rmdir_A,  $out_root);
  push(@rmfile_A, $minfo);
  push(@rmfile_A, $errfile);
}

# make sure the 'feature index' and 'set.index' forms of the same
# substitution give identical feature tables
my $ftr1 = `grep -v ^# va-entoy100a-iss88-1/va-entoy100a-iss88-1.vadr.ftr`;
my $ftr2 = `grep -v ^# va-entoy100a-iss88-2/va-entoy100a-iss88-2.vadr.ftr`;
$ftr2 =~ s/va-entoy100a-iss88-2/va-entoy100a-iss88-1/g;
is($ftr1, $ftr2, "feature index and set.index forms give identical .ftr output");

my $dir;
foreach $dir (@rmdir_A) {
  system("rm -rf $dir");
}
my $file;
foreach $file (@rmfile_A) {
  system("rm -f $file");
}
