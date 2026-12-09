use strict;
use warnings FATAL => 'all';
use Test::More tests => 17;

BEGIN {
    use_ok( 'vadr' )      || print "Bail out!\n";
}

# vdr_SafeFileNameString() and vdr_FeatureTypeAndTypeIndexFileString():
# feature types with characters outside [A-Za-z0-9._-] (e.g. 5'UTR) must
# not put those characters in output file names, and two types that are
# identical after removing them must not share a file name.

# vdr_SafeFileNameString()
my @in_A  = ("CDS", "5'UTR", "mat_peptide", "a b\$c(d)/e", "x.y-z_1", "'");
my @exp_A = ("CDS", "5UTR",  "mat_peptide", "abcde",       "x.y-z_1", "");
for(my $i = 0; $i < scalar(@in_A); $i++) { 
  is(vdr_SafeFileNameString($in_A[$i]), $exp_A[$i], "vdr_SafeFileNameString() $in_A[$i]");
}

# vdr_FeatureTypeAndTypeIndexFileString(), including a collision between 5'UTR and 5UTR
my @type_A     = ("5'UTR",  "CDS",   "mat_peptide",   "CDS",   "5UTR",   "3'UTR",  "gene",   "5'UTR");
my @exp_str_A  = ("5'UTR.1", "CDS.1", "mat_peptide.1", "CDS.2", "5UTR.1", "3'UTR.1", "gene.1", "5'UTR.2");
my @exp_file_A = ("5UTR.1",  "CDS.1", "mat_peptide.1", "CDS.2", "5UTR.2", "3UTR.1",  "gene.1", "5UTR.3");
my @ftr_info_AH = ();
foreach my $type (@type_A) { push(@ftr_info_AH, { "type" => $type }); }
for(my $i = 0; $i < scalar(@type_A); $i++) { 
  # unchanged: the string used for file contents
  is(vdr_FeatureTypeAndTypeIndexString(\@ftr_info_AH, $i, "."), $exp_str_A[$i], "vdr_FeatureTypeAndTypeIndexString() $i $type_A[$i]");
}
my %seen_H = ();
for(my $i = 0; $i < scalar(@type_A); $i++) { 
  $seen_H{vdr_FeatureTypeAndTypeIndexFileString(\@ftr_info_AH, $i)} = 1;
}
is(scalar(keys %seen_H), scalar(@type_A), "vdr_FeatureTypeAndTypeIndexFileString() returns a unique string per feature");
my $all_match = 1;
for(my $i = 0; $i < scalar(@type_A); $i++) { 
  if(vdr_FeatureTypeAndTypeIndexFileString(\@ftr_info_AH, $i) ne $exp_file_A[$i]) { $all_match = 0; }
}
is($all_match, 1, "vdr_FeatureTypeAndTypeIndexFileString() returns expected strings");
