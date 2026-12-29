#!/usr/bin/env perl
# EPN, Wed May  1 10:18:55 2019 [renamed to v-annotate.pl]
# EPN, Thu Feb 18 12:48:16 2016 [dnaorg_annotate.pl split off from dnaorg_annotate_genomes.pl]
# EPN, Mon Aug 10 10:39:33 2015 [development began on dnaorg_annotate_genomes.pl]
#
use strict;
use warnings;
use Getopt::Long qw(:config no_auto_abbrev);
use Time::HiRes qw(gettimeofday);
use Bio::Easel::MSA;
use Bio::Easel::Random;
use Bio::Easel::SqFile;

require "vadr.pm"; 
require "vadr_seed.pm"; 
require "sqp_opts.pm";
require "sqp_ofile.pm";
require "sqp_seq.pm";
require "sqp_seqfile.pm";
require "sqp_utils.pm";

#######################################################################################
# What this script does: 
#
# - Preliminaries: 
#   o processes options
#   o creates the output directory
#   o outputs program banner
#   o makes sure the required executables are executable
#   o validates and parses input config file
#   o validates input fasta doesn't have any duplicate ids
#
# - Runs v-annotate.pl with --cls_only for each model library
#   listed in config file
#
# - Parses --cls_only output to determine which sequences to
#   annotate with each defined model library
#
# - With -m (unless --noclsfb), reruns v-annotate.pl --cls_only
#   with HMM-based classification for sequences that matched no
#   library, against each library that has a CM file
#
# - For each model library with at least one sequence to annotate:
#   o fetches sequences to new fasta file
#   o runs v-annotate.pl again using options specified in config file
# 
# - Summarizes results and exits
#
#######################################################################################

# make sure required environment variables are set
my $env_vadr_scripts_dir = utl_DirEnvVarValid("VADRSCRIPTSDIR");
my $env_vadr_easel_dir   = utl_DirEnvVarValid("VADREASELDIR");
my $env_vadr_config_file = (exists $ENV{"VADRCONFIGFILE"}) ? $ENV{"VADRCONFIGFILE"} : undef;
my $env_vadr_install_dir = (exists $ENV{"VADRINSTALLDIR"}) ? $ENV{"VADRINSTALLDIR"} : undef;

my %execs_H = (); # hash with paths to all required executables
$execs_H{"v-annotate.pl"} = $env_vadr_scripts_dir  . "/v-annotate.pl";
$execs_H{"esl-reformat"}  = $env_vadr_easel_dir    . "/esl-reformat";
$execs_H{"esl-seqstat"}   = $env_vadr_easel_dir    . "/esl-seqstat";

utl_ExecHValidate(\%execs_H, undef);

#########################################################
# Command line and option processing using sqp_opts.pm
#
# opt_HH: 2D hash:
#         1D key: option name (e.g. "-h")
#         2D key: string denoting type of information 
#                 (one of "type", "default", "group", "requires", "incompatible", "preamble", "help")
#         value:  string explaining 2D key:
#                 "type":         "boolean", "string", "integer" or "real"
#                 "default":      default value for option
#                 "group":        integer denoting group number this option belongs to
#                 "requires":     string of 0 or more other options this option requires to work, each separated by a ','
#                 "incompatible": string of 0 or more other options this option is incompatible with, each separated by a ','
#                 "preamble":     string describing option for preamble section (beginning of output from script)
#                 "help":         string describing option for help section (printed if -h used)
#                 "setby":        '1' if option set by user, else 'undef'
#                 "value":        value for option, can be undef if default is undef
#
# opt_order_A: array of options in the order they should be processed
# 
# opt_group_desc_H: key: group number (integer), value: description of group for help output
my %opt_HH = ();      
my @opt_order_A = (); 
my %opt_group_desc_H = ();
my $g = 0; # option group

# Add all options to %opt_HH and @opt_order_A.
# This section needs to be kept in sync (manually) with the &GetOptions call below
#     option            type       default group   requires incompat    preamble-output                                   help-output    
opt_Add("-h",           "boolean", 0,          0,    undef, undef,      undef,                                            "display this help",                                  \%opt_HH, \@opt_order_A);

$opt_group_desc_H{++$g} = "basic options";
#     option            type       default group   requires incompat    preamble-output                                                                            help-output    
opt_Add("-f",           "boolean", 0,         $g,    undef, undef,      "force directory overwrite",                                                               "force; if output dir exists, overwrite it",   \%opt_HH, \@opt_order_A);
opt_Add("-m",           "boolean", 0,         $g,    undef, undef,      "allow matches to multiple model libraries",                                               "allow matches to multiple model libraries", \%opt_HH, \@opt_order_A);
opt_Add("-c",           "string",  0,         $g,    undef, undef,      "use config file <s> instead of default in \$VADRCONFIGFILE",                              "use config file <s> instead of default in \$VADRCONFIGFILE", \%opt_HH, \@opt_order_A);
opt_Add("-v",           "boolean", 0,         $g,    undef, undef,      "be verbose",                                                                              "be verbose; output commands to stdout as they're run", \%opt_HH, \@opt_order_A);
opt_Add("--first",      "boolean", 0,         $g,    undef,"--lone",    "if a seq matches > 1 model library, use first one [df: use best scoring]",                 "if a seq matches > 1 model library, use first one [df: use best scoring]", \%opt_HH, \@opt_order_A);
opt_Add("--cpu",        "integer", 0,         $g,     "-m", undef,      "with -m, parallelize classification stage across <n> CPU workers",                        "with -m, parallelize classification stage across <n> CPU workers", \%opt_HH, \@opt_order_A);
opt_Add("--lone",       "boolean", 0,         $g,    undef, undef,      "exit if at least one sequence matches to multiple libraries",                             "exit if at least one sequence matches to multiple libraries", \%opt_HH, \@opt_order_A);
opt_Add("--origfa",     "boolean", 0,         $g,    undef,   undef,    "do not copy fasta file prior to analysis, use original",                                  "do not copy fasta file prior to analysis, use original", \%opt_HH, \@opt_order_A);
opt_Add("--keep",       "boolean", 0,         $g,    undef, undef,      "leaving intermediate files on disk",                                                      "do not remove intermediate files, keep them all on disk", \%opt_HH, \@opt_order_A);
opt_Add("--noclsfb",    "boolean", 0,         $g,     "-m", undef,      "do not rescan seqs that match no library with HMM-based classification",                  "with -m, do not rescan seqs that match no library using HMMs", \%opt_HH, \@opt_order_A);
opt_Add("--clsfb_minbit", "real",  20,        $g,     "-m","--noclsfb", "set minimum bit score for a match when rescanning seqs that match no library to <x>",     "with -m, set minimum bit score for a match in HMM rescan to <x>", \%opt_HH, \@opt_order_A);
#     option            type       default group   requires incompat    preamble-output                                                                            help-output    
$opt_group_desc_H{++$g} = "options for specifying which model libraries to use";
opt_Add("--only",        "string", 0,         $g,   undef,"--skip",     "only use the model library(ies) in comma separated string <s>",                           "only use the model library(ies) in comma separated string <s>",   \%opt_HH, \@opt_order_A);
opt_Add("--skip",        "string", 0,         $g,   undef,"--only",     "do not use the model library(ies) in comma separated string <s>",                         "do not use the model library(ies) in comma separated string <s>", \%opt_HH, \@opt_order_A);
#     option            type       default group   requires incompat    preamble-output                                                                            help-output    
$opt_group_desc_H{++$g} = "options related to the sampling of sequences for determining model library to use";
opt_Add("--all",        "boolean", 0,         $g,   undef, undef,       "do not sample, pick model library(ies) based on all sequences (auto turned on if -m used)", "do not sample, pick model library(ies) based on all sequences (auto turned on if -m used)", \%opt_HH, \@opt_order_A);
opt_Add("--s_nseq",     "integer", 3,         $g,   undef, "--all",     "set the number of sequences to sample to <n>",                                            "set the number of sequences to sample to <n>", \%opt_HH, \@opt_order_A);
opt_Add("--s_beg",      "boolean", 0,         $g,   undef, "--all",     "sample sequences from the beginning of the file, not randomly",                           "sample sequences from the beginning of the file, not randomly", \%opt_HH, \@opt_order_A);
opt_Add("--s_seed",     "integer", 181,       $g,undef,"--all,--s_beg", "set the random number generator seed to <n>",                                             "set the random number generator seed to <n>", \%opt_HH, \@opt_order_A);
#     option            type       default group   requires incompat    preamble-output                                                                            help-output    
$opt_group_desc_H{++$g} = "options for listing information on models and exiting";
opt_Add("--l_all",        "boolean", 0,         $g,    undef, undef,    "list all info about all model libraries in the config file and exit",                     "list all info about all model libraries in the config file and exit", \%opt_HH, \@opt_order_A);
opt_Add("--l_lib",        "string", 0,          $g,    undef, undef,    "list all info about model library with key <s> in the config file and exit",              "list all info about model library with key <s> in the config file and exit", \%opt_HH, \@opt_order_A);
opt_Add("--l_dir",        "boolean", 0,         $g,    undef, undef,    "list all model library directories in the config file and exit",                          "list all model library directories in the config file and exit", \%opt_HH, \@opt_order_A);
opt_Add("--l_opt",        "boolean", 0,         $g,    undef, undef,    "list all model library v-annotate.pl options in the config file and exit",                "list all model library v-annotate.pl options in the config file and exit", \%opt_HH, \@opt_order_A);
opt_Add("--l_mdl",        "boolean", 0,         $g,    undef, undef,    "list all models in the model libraries in the config file and exit",                      "list all models in the model libraries in the config file and exit", \%opt_HH, \@opt_order_A);

# This section needs to be kept in sync (manually) with the opt_Add() section above
my %GetOptions_H = ();
my $options_okay = 
    &GetOptions('h'        => \$GetOptions_H{"-h"}, 
# basic options
                'f'        => \$GetOptions_H{"-f"},
                'm'        => \$GetOptions_H{"-m"}, 
                'c=s'      => \$GetOptions_H{"-c"},
                'v'        => \$GetOptions_H{"-v"},
                'cpu=s'    => \$GetOptions_H{"--cpu"}, 
                'first'    => \$GetOptions_H{"--first"},
                'lone'     => \$GetOptions_H{"--lone"}, 
                'origfa'   => \$GetOptions_H{"--origfa"},
                'keep'     => \$GetOptions_H{"--keep"}, 
                'noclsfb'  => \$GetOptions_H{"--noclsfb"}, 
                'clsfb_minbit=s' => \$GetOptions_H{"--clsfb_minbit"}, 
                'only=s'   => \$GetOptions_H{"--only"}, 
                'skip=s'   => \$GetOptions_H{"--skip"}, 
                'all'      => \$GetOptions_H{"--all"}, 
                's_nseq=s' => \$GetOptions_H{"--s_nseq"},
                's_beg'    => \$GetOptions_H{"--s_beg"},
                's_seed=s' => \$GetOptions_H{"--s_seed"},
                'l_all'    => \$GetOptions_H{"--l_all"},
                'l_lib=s'  => \$GetOptions_H{"--l_lib"},
                'l_dir'    => \$GetOptions_H{"--l_dir"},
                'l_opt'    => \$GetOptions_H{"--l_opt"},
                'l_mdl'    => \$GetOptions_H{"--l_mdl"});

my $total_seconds = -1 * ofile_SecondsSinceEpoch(); # by multiplying by -1, we can just add another secondsSinceEpoch call at end to get total time
my $execname_opt  = $GetOptions_H{"--execname"};
my $executable    = (defined $execname_opt) ? $execname_opt : "v-scan.pl";
my $usage         = "Usage: $executable [-options] <fasta file to annotate> <output directory to create>";
my $synopsis      = "$executable :: scan and annotate sequences against VADR model libraries ";
my $date          = scalar localtime();
my $version       = "1.8";
my $releasedate   = "Dec 2026";
my $pkgname       = "VADR";

# make *STDOUT file handle 'hot' so it automatically flushes whenever we print to it
select *STDOUT;
$| = 1;

# print help and exit if necessary
if((! $options_okay) || ($GetOptions_H{"-h"})) { 
  ofile_OutputBanner(*STDOUT, $pkgname, $version, $releasedate, $synopsis, $date, undef);
  opt_OutputHelp(*STDOUT, $usage, \%opt_HH, \@opt_order_A, \%opt_group_desc_H);
  if(! $options_okay) { die "ERROR, unrecognized option;"; }
  else                { exit 0; } # -h, exit with 0 status
}

# set options in opt_HH
opt_SetFromUserHash(\%GetOptions_H, \%opt_HH);

# validate options (check for conflicts)
opt_ValidateSet(\%opt_HH, \@opt_order_A);

my $do_verbose   = opt_Get("-v",       \%opt_HH);
my $do_multi     = opt_Get("-m",       \%opt_HH);
my $do_keep      = opt_Get("--keep",   \%opt_HH);

# related to sampling
my $sample_nseq   = opt_Get("--s_nseq", \%opt_HH);
my $do_sample_beg = opt_Get("--s_beg",  \%opt_HH);
my $rand_seed     = opt_Get("--s_seed", \%opt_HH);
my $do_all        = ($do_multi || opt_Get("--all", \%opt_HH)) ? 1 : 0;
my $do_sample     = ($do_all) ? 0 : 1;

# parse config file, we do this early so we can handle -l      
my $config_file = $env_vadr_config_file; # this may be undef
if(opt_IsUsed("-c", \%opt_HH)) {
  $config_file = opt_Get("-c", \%opt_HH);
  utl_FileValidateExistsAndNonEmpty($config_file, "config file specified with -c", undef, 1, undef); # '1' says: die if it doesn't exist or is empty
}
else {
  if(! defined $config_file) {
    die "\nERROR, the environment variable \$VADRCONFIGFILE is not set,\neither set it as the path to the v-scan.pl config file or use the -c option\n";
  }
  utl_FileValidateExistsAndNonEmpty($config_file, "config file defined by env variable \$VADRCONFIGFILE", undef, 1, undef); # '1' says: die if it doesn't exist or is empty
}

my @okey_A = ();        # array of option keys, read from config file
my %okey_mdir_H   = (); # hash of model directories for each options key, read from config file, key is options key
my %okey_opts_H   = (); # hash of options for each option key, read from config file, key is options key
my %okey_mkey_H   = (); # hash of model keys for each option key, read from config file, key is options key
my %other_okey_HA = (); # hash of arrays, key is option key $okey, value is array of other okeys ($okey2) that
                        # use $okey as mkey, e.g. $okey = "flavi", @{$other_okey_HA{"flavi"} = ("dengue", "hcv")

# Some notes on the config file
# Format of the config file:
# - one line per 'options key': specific set of v-annotate.pl options to use for a set of models
# - 3 fields: 'options_key' 'model_dir' 'options'
# - First two fields are white space delimited, all remaining text is 
#   combined to make field 3 (that is, field 3 contains whitespace)
#
# Rule for how we determine <s> value for --mkey <s> to pass to v-annotate.pl:
# 1. It is <s> from --mkey <s> if --mkey <s> exists in the 'options' string (field 3)
# 2. Else it is 'options_key'
# 
# This means that multiple, different 'options_key' values can use the same model directory.
# This allows us to have a different line for 'options_key' values 'norovirus' and 'calici'.
# for example, but have them both use --mkey calici for the --cls_only classification stage.
# Any sequences that match best to 'norovirus' will be rerun using v-annotate.pl with the
# options string for 'norovirus'. For sequences to 'match best' to norovirus, they must
# match to a model in the 'calici' library that has either a name, group or subgroup that
# is 'norovirus' (*after removing special characters and converting to lowercase*).
# The validate_okey_mkey_values_and_fill_other_okey_HA() subroutine checks that at least
# one model in each library $okey (e.g. 'calici') meets this criteria for every $okey2
# that uses $okey as its model key (e.g. 'norovirus').
# 
parse_config_file($config_file, $env_vadr_install_dir, \@okey_A, \%okey_mdir_H, \%okey_opts_H, \%okey_mkey_H, \%opt_HH, undef);

# determine which model libraries are installed, a library listed in the config
# file may be absent (e.g. a partial install), we skip those (see skip_uninstalled_libraries())
my %okey_minfo_H     = (); # key is okey, value is path to model info file its library must include
my %okey_installed_H = (); # key is okey, value is '1' if its model library is installed, else '0'
determine_installed_libraries(\@okey_A, \%okey_mdir_H, \%okey_mkey_H, \%okey_minfo_H, \%okey_installed_H);
validate_okey_mkey_values_and_fill_other_okey_HA(\@okey_A, \%okey_mdir_H, \%okey_mkey_H, \%okey_installed_H, \%other_okey_HA);

# enforce that --only and --skip options are valid, and update hashes to remove unwanted keys
my $okey;
my %okey2skip_clsonly_H = (); # key is okey, value is '1' if we should skip this okey in
                              # clsonly stage due to --only --skip options, else 0
my %okey2skip_ant_H     = (); # key is okey, value is '1' if we should skip this okey in
                              # annotation stage due to --only --skip options, else 0
foreach $okey (@okey_A) {
  $okey2skip_clsonly_H{$okey} = 0;
  $okey2skip_ant_H{$okey}     = 0;
}
if((opt_IsUsed("--only", \%opt_HH)) || (opt_IsUsed("--skip", \%opt_HH))) { 
  only_skip_options(\@okey_A, \%other_okey_HA, \%okey2skip_clsonly_H, \%okey2skip_ant_H, \%opt_HH);
}

# handle --l (list) options, if any of these are selected we just output info and exit
# we do not run v-annotate.pl on any sequences
if(opt_IsUsed("--l_all", \%opt_HH) ||
   opt_IsUsed("--l_lib", \%opt_HH) ||
   opt_IsUsed("--l_dir", \%opt_HH) ||
   opt_IsUsed("--l_opt", \%opt_HH) ||
   opt_IsUsed("--l_mdl", \%opt_HH)) {
  list_options($config_file, \@okey_A, \%okey_mdir_H, \%okey_opts_H, \%okey_mkey_H, \%okey_installed_H, \%other_okey_HA, $pkgname, $version, $releasedate, \%opt_HH);
  exit 0;
}

# skip any model libraries that are not installed, this dies if a library
# specified with --only is not installed or if no libraries remain
my @uninstalled_warning_A = (); # warnings about skipped libraries, output once log file is open
skip_uninstalled_libraries(\@okey_A, \%okey_mkey_H, \%okey_minfo_H, \%okey_installed_H, \%okey2skip_clsonly_H, \%okey2skip_ant_H, \@uninstalled_warning_A, \%opt_HH);

# check that number of command line args is correct
if(scalar(@ARGV) != 2) {   
  print "Incorrect number of command line arguments.\n";
  print $usage;
  print "\nTo see more help on available options, do $executable -h\n\n";
  exit(1);
}

my ($orig_in_fa_file, $dir) = (@ARGV);

#############################
# create the output directory
#############################
my $cmd;               # a command to run with utl_RunCommand()
my @early_cmd_A = ();  # array of commands we run before our log file is opened

if($dir =~ m/\/$/) { 
  $dir =~ s/\/$//; # remove final '/' if it exists
} 
my $dir_bad_chars = vdr_NameShellUnsafeCharacters($dir, 1);
if($dir_bad_chars ne "") { 
  die "ERROR, output directory name $dir contains character(s) that are not allowed: $dir_bad_chars\nOutput directory names may contain only letters, digits, '/' and the characters . _ -\n";
}
if(-d $dir) { 
  $cmd = "rm -rf $dir";
  if(opt_Get("-f", \%opt_HH)) { utl_RunCommand($cmd, opt_Get("-v", \%opt_HH), 0, undef); push(@early_cmd_A, $cmd); }
  else                        { die "ERROR directory named $dir already exists. Remove it, or use -f to overwrite it."; }
}
if(-e $dir) { 
  $cmd = "rm $dir";
  if(opt_Get("-f", \%opt_HH)) { utl_RunCommand($cmd, opt_Get("-v", \%opt_HH), 0, undef); push(@early_cmd_A, $cmd); }
  else                       { die "ERROR a file named $dir already exists. Remove it, or use -f to overwrite it."; }
}

# create the dir
$cmd = "mkdir $dir";
utl_RunCommand($cmd, opt_Get("-v", \%opt_HH), 0, undef);
push(@early_cmd_A, $cmd);

my $dir_tail = $dir;
$dir_tail =~ s/^.+\///; # remove all but last dir
my $out_root = $dir . "/" . $dir_tail . ".vadr";

#############################################
# output program banner and open output files
#############################################
# output preamble
my @arg_desc_A = ("sequence file", "output directory");
my @arg_A      = ($orig_in_fa_file, $dir);
my %extra_H    = ();
$extra_H{"\$VADRSCRIPTSDIR"}  = $env_vadr_scripts_dir;
$extra_H{"\$VADRCONFIGFILE"}  = (defined $env_vadr_config_file) ? $env_vadr_config_file : "undef";
ofile_OutputBanner(*STDOUT, $pkgname, $version, $releasedate, $synopsis, $date, \%extra_H);
opt_OutputPreamble(*STDOUT, \@arg_desc_A, \@arg_A, \%opt_HH, \@opt_order_A);

# open the log and command files:
# set output file names and file handles, and open those file handles
my %ofile_info_HH = ();  # hash of information on output files we created,
                         # 1D keys: 
                         #  "fullpath":  full path to the file
                         #  "nodirpath": file name, full path minus all directories
                         #  "desc":      short description of the file
                         #  "FH":        file handle to output to for this file, maybe undef
                         # 2D keys (at least initially)
                         #  "log":  log file of what's output to stdout
                         #  "cmd":  command file with list of all commands executed
                         #  "list": file with list of all output files created

# open the log and command files 
ofile_OpenAndAddFileToOutputInfo(\%ofile_info_HH, "log",  $out_root . ".log",      1, 1, "Output printed to screen");
ofile_OpenAndAddFileToOutputInfo(\%ofile_info_HH, "cmd",  $out_root . ".cmd",      1, 1, "List of executed commands");
ofile_OpenAndAddFileToOutputInfo(\%ofile_info_HH, "list", $out_root . ".filelist", 1, 1, "List and description of all output files");
my $log_FH = $ofile_info_HH{"FH"}{"log"};
my $cmd_FH = $ofile_info_HH{"FH"}{"cmd"};
my $FH_HR  = $ofile_info_HH{"FH"};
# output files are all open, if we exit after this point, we'll need
# to close these first.

# now we have the log file open, output the banner there too
ofile_OutputBanner($log_FH, $pkgname, $version, $releasedate, $synopsis, $date, \%extra_H);
opt_OutputPreamble($log_FH, \@arg_desc_A, \@arg_A, \%opt_HH, \@opt_order_A);

# output any commands we already executed to $log_FH
foreach $cmd (@early_cmd_A) { 
  print $cmd_FH $cmd . "\n";
}

# output warnings about any model libraries we are skipping because they are not installed
foreach my $warning (@uninstalled_warning_A) { 
  ofile_OutputString($log_FH, 1, $warning);
}

##############################################
# Validate that we have all the files we need
##############################################
my $progress_w = 60; # the width of the left hand column in our progress output, hard-coded
my $start_secs = ofile_OutputProgressPrior("Validating input", $progress_w, $log_FH, *STDOUT);

utl_FileValidateExistsAndNonEmpty($orig_in_fa_file, "input fasta sequence file", undef, 1, \%{$ofile_info_HH{"FH"}}); # '1' says: die if it doesn't exist or is empty
my @to_remove_A   = (); # list of files to remove at end of subroutine, if --keep not used

ofile_OutputProgressComplete($start_secs, undef, $log_FH, *STDOUT);

###########################################
# Copy and validate the input sequence file
###########################################
my $in_fa_file = undef;
if(opt_Get("--origfa", \%opt_HH)) { 
  # --origfa: analyze original fasta file, do not copy it
  $in_fa_file = $orig_in_fa_file;
  if(-e $in_fa_file . ".ssi") { unlink $in_fa_file . ".ssi"}; # remove SSI file if it exists, it may be out of date
}
else { 
  # default: copy original fasta file and analyze that, but don't just copy it, 
  # use 'esl-reformat fasta', this was introduced to sidestep some mysterious 
  # SSI related issues
  $in_fa_file = $out_root . ".in.fa";
  utl_RunCommand($execs_H{"esl-reformat"} . " fasta $orig_in_fa_file > $in_fa_file", opt_Get("-v", \%opt_HH), 0, $FH_HR);
  ofile_AddClosedFileToOutputInfo(\%ofile_info_HH, "cp.in.fasta", $in_fa_file, $do_keep, $do_keep, "copy of input fasta file");
  push(@to_remove_A, $in_fa_file);
  push(@to_remove_A, $in_fa_file . ".ssi");
}
my $seqstat_file = $out_root . ".seqstat";
my @seq_name_A = (); # [0..$i..$nseq-1]: name of sequence $i in input file, we actually don't need this but sqf_EslSeqstatOptAParse requires it
my %seq_len_H = ();  # key: sequence name (guaranteed to be unique), value: seq length, we actually don't need this but sqf_EslSeqstatOptAParse requires it
utl_RunCommand($execs_H{"esl-seqstat"} . " --dna -a $in_fa_file > $seqstat_file", opt_Get("-v", \%opt_HH), 0, $FH_HR);
ofile_AddClosedFileToOutputInfo(\%ofile_info_HH, "seqstat", $seqstat_file, 1, 1, "esl-seqstat -a output for input fasta file");
sqf_EslSeqstatOptAParse($seqstat_file, \@seq_name_A, \%seq_len_H, $FH_HR);

my $in_sqfile = Bio::Easel::SqFile->new({ fileLocation => $in_fa_file }); # the sequence file object
my $in_nseq   = $in_sqfile->nseq_ssi;
my $sample_in_fa_file = undef;
my $rand = undef;

# if $do_sample, create the smaller file we'll use for classifying
my @okey_clsonly_used_A = ();
my $n_okey_clsonly = 0;            
my $okey_width = 0;
foreach $okey (@okey_A) {
  if(($okey_mkey_H{$okey} eq $okey) && (! $okey2skip_clsonly_H{$okey})) { # we don't run clsonly mode when okey != mkey, and skip any due to --skip or --only
    push(@okey_clsonly_used_A, $okey);
    if(length($okey) > $okey_width) { $okey_width = length($okey); }
    $n_okey_clsonly++;
  }
}
# determine whether we need the classification stage: this depends on the
# number of option keys we could annotate with, NOT the number of model
# libraries, because multiple option keys can share one library (e.g. dengue,
# hcv and flavi all use the flavi library) and each sequence must be
# assigned to just one of them (26_0903-017)
my $n_okey_ant_possible = 0; # number of okeys that could be used for annotation
foreach $okey (@okey_A) {
  if(! $okey2skip_ant_H{$okey}) { $n_okey_ant_possible++; }
}
my $do_clsonly = (($n_okey_ant_possible > 1) && ($n_okey_clsonly > 0)) ? 1 : 0;
# if we only have one option key to annotate with, we don't need to sample
if(! $do_clsonly) { $do_sample = 0; }

# With -m, unless --noclsfb, determine which libraries sequences that match
# no library will be rescanned against with HMM-based classification (see
# below): those that have a CM file. HMM-based classification also requires
# the cmpress index files for the CM file, so if a library has a CM file
# but not those files, the library is not installed correctly and we exit
# in error. We check this here, before the classification stage, so that
# whether we exit does not depend on whether any sequences match no library.
my @clsfb_okey_A   = (); # okeys to rescan unmatched sequences against
my $do_clsfb       = (($do_clsonly) && ($do_multi) && (! opt_Get("--noclsfb", \%opt_HH))) ? 1 : 0;
if($do_clsfb) {
  foreach $okey (@okey_clsonly_used_A) {
    my $cm_file = $okey_mdir_H{$okey} . "/" . mkey_from_opts($okey, $okey_opts_H{$okey}) . ".cm";
    if(-e $cm_file) {
      foreach my $sfx ("", ".i1f", ".i1i", ".i1m", ".i1p") {
        if(! -s $cm_file . $sfx) {
          ofile_FAIL("ERROR, model library $okey has CM file $cm_file,\nbut " . (($sfx eq "") ? "that file is empty" : "its cmpress index file $cm_file$sfx does not exist or is empty") . ".\nTo fix, run 'cmpress -F $cm_file', or use --noclsfb to skip rescanning unmatched sequences with HMMs.\n", 1, $FH_HR);
        }
      }
      push(@clsfb_okey_A, $okey);
    }
  }
}

if($do_sample) {
  if($sample_nseq >= $in_nseq) {
    # num to sample meets or exceeds number of seqs in file, look at all of them in original file
    $sample_in_fa_file = $in_fa_file;
    $sample_nseq = $in_nseq;
  }
  else { # we'll take a subset of all sequences for classification
    ofile_OutputProgressPrior("Sampling $sample_nseq sequences to use for classification", $progress_w, $log_FH, *STDOUT);
    $sample_in_fa_file = $out_root . ".sample.in.fa";
    if($do_sample_beg) { # takes first $sample_nseq sequences
      $in_sqfile->fetch_consecutive_seqs($sample_nseq, "", 60, $sample_in_fa_file);
    }
    else { # ! $do_sample_beg, sample randomly
      $rand = Bio::Easel::Random->new({ seed => $rand_seed }); # the RNG
      my %chosen_H = ();
      open(FA, ">", $sample_in_fa_file) || ofile_FileOpenFailure($sample_in_fa_file, "v-scan", $!, "writing", $FH_HR);
      my $nchosen = 0;
      my $nrolls  = 0;
      while($nchosen < $sample_nseq) {
        my $j = $rand->roll($in_nseq);
        if(! defined $chosen_H{$j}) {
          print FA $in_sqfile->fetch_seq_to_fasta_string_given_ssi_number($j, 60) . "\n";
          $chosen_H{$j} = 1; # so we don't pick same seq twice
          $nchosen++;
        }
        $nrolls++;
        if($nrolls > (100 * $sample_nseq)) {
          ofile_FAIL("ERROR, unexpectedly taking too many random rolls to pick $sample_nseq seqs, try a different strategy", 1, $FH_HR);
        }
      }
    }
    push(@to_remove_A, $sample_in_fa_file);
    push(@to_remove_A, $sample_in_fa_file . ".ssi");
    ofile_OutputProgressComplete($start_secs, undef, $log_FH, *STDOUT);
  } # end of else entered if ($sample_nseq < $in_nseq)
} # end of 'if($do_sample)'
else {
  $sample_nseq = $in_nseq;
}

##################################################
# For each model key, run v-annotate.pl --cls_only
##################################################
my %clsonly_outdir_H = (); # hash of --cls_only output directories
my %sqc_H = ();            # hash of --cls_only sqc files
my $clsonly_fa_file = ($do_sample) ? $sample_in_fa_file : $in_fa_file;
my @clsonly_outdir_A = ();
my $keep_opt   = ($do_keep) ? "--keep" : "";
my $mkey_opt2use = "";
my $mlist_opt2use = "";
my $split_cpu_opt2use = (opt_IsUsed("--cpu", \%opt_HH)) ? "--split --cpu " . opt_Get("--cpu", \%opt_HH) : ""; 
    
if($do_clsonly) { # if we only have 1 option key to annotate with, we skip the --cls_only stage
  foreach $okey (@okey_clsonly_used_A) {
    $clsonly_outdir_H{$okey} = $dir_tail . "/" . $dir_tail . ".clsonly." . $okey;
    push(@clsonly_outdir_A, $clsonly_outdir_H{$okey});
    $sqc_H{$okey} = $clsonly_outdir_H{$okey} . "/" . $dir_tail . ".clsonly." . $okey . ".vadr.sqc";
    # determine --mkey option to use, this is --mkey $okey unless specified in config file options string
    $mkey_opt2use  = "--mkey " . mkey_from_opts($okey, $okey_opts_H{$okey});
    $mlist_opt2use = mlist_from_opts($okey_opts_H{$okey});

    $cmd = $execs_H{"v-annotate.pl"} . " -f $split_cpu_opt2use -s --origfa --cls_only $mkey_opt2use --mdir $okey_mdir_H{$okey} $mlist_opt2use $keep_opt $clsonly_fa_file $clsonly_outdir_H{$okey}";
    if(! $do_verbose) { $cmd .= " > /dev/null"; }
    my $start_secs = ofile_OutputProgressPrior(sprintf("Scanning $sample_nseq sequence%s against %-*s library ", ($sample_nseq == 1) ? "" : "s", $okey_width, $okey), $progress_w, $log_FH, *STDOUT);
    utl_RunCommand($cmd, opt_Get("-v", \%opt_HH), 0, $FH_HR);
    ofile_OutputProgressComplete($start_secs, undef, $log_FH, *STDOUT);
  }
}

#######################################################################
# Parse --cls_only sqc files to determine which seqs match best to
# each library, need to look at all sqc files before assigning
# sequences to a mkey because we may be determining best library based
# on score
#######################################################################
my %seq_H         = ();   # 'exists' hash, key is sequence name, value is always '1' 
my @seq_A         = ();   # array of sequence names
my %seq_okey_H    = ();   # key is seq name, value is best okey for this sequence
my %seq_mdl_H     = ();   # key is seq name, value is best model for this sequence
my %seq_sc_H      = ();   # key is seq name, value is score for best model for this sequence
my %seq_exc_okey_H = ();  # key is seq name, value is okey of first library excluded from annotation (by --only or --skip)
                          # that this sequence matched, only used to report sequences that match no library
if($do_clsonly) { 
  foreach $okey (@okey_clsonly_used_A) {
    parse_sqc_clsonly_file($sqc_H{$okey}, $okey, \@{$other_okey_HA{$okey}}, \%okey2skip_ant_H, \%seq_H, \@seq_A, \%seq_okey_H, \%seq_mdl_H, \%seq_sc_H, \%seq_exc_okey_H, \%opt_HH, $FH_HR);
  }
}

#######################################################################
# With -m, unless --noclsfb, rescan sequences that matched no library
# (and no excluded library) with HMM-based classification
# (v-annotate.pl --cls_only without -s) against each library that has
# a CM file (@clsfb_okey_A, determined above). The blastn-based
# classification above requires a blastn hit of at least 50 bits to a
# library's model sequences, which short fragments from variable regions
# may lack. Results are parsed with parse_sqc_clsonly_file() so the same
# best-scoring library rule is applied among the rescanned libraries.
# Only sequences that matched no library are rescanned, so the library
# assigned to any other sequence cannot change.
#######################################################################
my @clsfb_outdir_A = (); # --cls_only output directories for the rescan, one per okey in @clsfb_okey_A
if(($do_clsfb) && (scalar(@clsfb_okey_A) > 0)) {
  my @clsfb_seq_A = (); # sequences that matched no library
  foreach my $seqname (@seq_A) {
    if((! defined $seq_okey_H{$seqname}) && (! defined $seq_exc_okey_H{$seqname})) {
      push(@clsfb_seq_A, $seqname);
    }
  }
  my $clsfb_nseq = scalar(@clsfb_seq_A);
  if($clsfb_nseq > 0) {
    my $clsfb_fa_file = $dir_tail . "/" . $dir_tail . ".clsfb.fa";
    $in_sqfile->fetch_seqs_given_names(\@clsfb_seq_A, 60, $clsfb_fa_file);
    ofile_AddClosedFileToOutputInfo(\%ofile_info_HH, "clsfb.fa", $clsfb_fa_file, $do_keep, $do_keep, "fasta file with sequences that matched no library, rescanned with HMMs");
    push(@to_remove_A, $clsfb_fa_file);
    push(@to_remove_A, $clsfb_fa_file . ".ssi");
    foreach $okey (@clsfb_okey_A) {
      my $clsfb_outdir = $dir_tail . "/" . $dir_tail . ".clsfb." . $okey;
      push(@clsfb_outdir_A, $clsfb_outdir);
      my $clsfb_sqc = $clsfb_outdir . "/" . $dir_tail . ".clsfb." . $okey . ".vadr.sqc";
      $mkey_opt2use  = "--mkey " . mkey_from_opts($okey, $okey_opts_H{$okey});
      $mlist_opt2use = mlist_from_opts($okey_opts_H{$okey});
      # --minbit sets the minimum cmsearch bit score; v-annotate.pl's default (-10) lets
      # through noise-level hits that would otherwise match unrelated sequences to a library
      $cmd = $execs_H{"v-annotate.pl"} . " -f $split_cpu_opt2use --origfa --cls_only --minbit " . opt_Get("--clsfb_minbit", \%opt_HH) . " $mkey_opt2use --mdir $okey_mdir_H{$okey} $mlist_opt2use $keep_opt $clsfb_fa_file $clsfb_outdir";
      if(! $do_verbose) { $cmd .= " > /dev/null"; }
      my $start_secs = ofile_OutputProgressPrior(sprintf("Rescanning $clsfb_nseq unmatched seq%s against %-*s (HMM) ", ($clsfb_nseq == 1) ? "" : "s", $okey_width, $okey), $progress_w, $log_FH, *STDOUT);
      utl_RunCommand($cmd, opt_Get("-v", \%opt_HH), 0, $FH_HR);
      ofile_OutputProgressComplete($start_secs, undef, $log_FH, *STDOUT);
      parse_sqc_clsonly_file($clsfb_sqc, $okey, \@{$other_okey_HA{$okey}}, \%okey2skip_ant_H, \%seq_H, \@seq_A, \%seq_okey_H, \%seq_mdl_H, \%seq_sc_H, \%seq_exc_okey_H, \%opt_HH, $FH_HR);
    }
  }
}
    
# Fill per-okey lists of sequences that match best to each okey
my %seqlist_HA = ();     # key is okey, value is array of sequences that match to (and will be annotated with) this okey
my $n_okey_ant_used = 0; # number of okeys we have at least one sequence to rerun v-annotate.pl for
my %okey_ct_H  = ();     # key is okey, value is number of seqs assigned to that okey, 'undef' if 0
if($do_clsonly) {
  foreach my $seqname (@seq_A) {
    if(defined $seq_okey_H{$seqname}) {
      my $okey = $seq_okey_H{$seqname};
      my $mdl  = $seq_mdl_H{$seqname};
      if(! defined $seqlist_HA{$okey}) {
        @{$seqlist_HA{$okey}} = ();
        $okey_ct_H{$okey} = 0;
        $n_okey_ant_used++;
      }
      push(@{$seqlist_HA{$okey}}, $seqname);
      $okey_ct_H{$okey}++;
    }
  } 

  # exit if we have more than one okeys to annotate with, and -m not used
  if((! $do_multi) && ($n_okey_ant_used > 1)) {
    my $die_str = "";
    my $okey_str = "";
    foreach $okey (sort keys %seqlist_HA) {
      if($okey_str ne "") { $okey_str .= ", "; }
      $okey_str .= $okey;
      ofile_OpenAndAddFileToOutputInfo(\%ofile_info_HH, "$okey.seqlist", $out_root . "." . $okey . ".seqlist", 1, 1, "list of sequences matching $okey");
      $die_str .= sprintf("List of " . scalar(@{$seqlist_HA{$okey}}) . " sequence%s matching $okey listed in " . $out_root . "." . $okey . ".seqlist\n", (scalar(@{$seqlist_HA{$okey}}) == 1) ? "" : "s");
      foreach my $seqname (@{$seqlist_HA{$okey}}) { 
        ofile_OutputString($ofile_info_HH{"FH"}{"$okey.seqlist"}, 0, $seqname . "\n");
      }
    }
    # ofile_FAIL will close all open FHs in %ofile_info_HH
    ofile_FAIL("ERROR, -m not used but found matches to multiple libraries: $okey_str\n$die_str", 1, $FH_HR);
  }
}
else {
  $n_okey_ant_used = 1; # we didn't run in clsonly because we only have 1 option key to annotate with
}

###########################################################################
# Re-run v-annotate.pl for each model key that at least one seq matched to
###########################################################################
my @okey_ant_used_A  = (); # array of the okeys we will run v-annotate.pl in annotation mode for 
my @ant_outdir_A     = (); # array of output directories we will create 
my @mdl_file_A       = (); # array of mdl files to output before exiting
my @alc_file_A       = (); # array of alc files to output before exiting
my @log_file_A       = (); # array of log files to process before exiting
my $okey_fa_file     = undef;
my $progress_str     = undef;
my $ant_okey_width   = 0;   # max length of any okey we will annotate for
# first get max width of okey used
foreach $okey (@okey_A) {
  if(defined $seqlist_HA{$okey}) {
    if(length($okey) > $ant_okey_width) { $ant_okey_width = length($okey); }
  }
}
if($n_okey_ant_used > 0) { 
  foreach $okey (@okey_A) {
    if((defined $seqlist_HA{$okey}) || ((! $do_clsonly) && (! $okey2skip_ant_H{$okey}))) { # if ! $do_clsonly, we didn't run --cls_only mode
      # if we only have 1 library to annotate with, annotate all sequences with it, unless
      # -m was used and we ran the classification stage, in which case we only annotate the
      # sequences that matched this library, so that sequences that matched no library are 
      # not annotated (they are reported in the combined output files, see output_combined_files())
      if(($n_okey_ant_used == 1) && ((! $do_multi) || (! $do_clsonly))) { 
        $okey_fa_file = $in_fa_file;
        $progress_str = "Annotating $in_nseq sequences with $okey model library ";
      }
      else {
        $okey_fa_file = $dir_tail . "/" . $dir_tail . "." . $okey . ".fa";
        $in_sqfile->fetch_seqs_given_names(\@{$seqlist_HA{$okey}}, 60, $okey_fa_file);
        ofile_AddClosedFileToOutputInfo(\%ofile_info_HH, "$okey.fa", $okey_fa_file, 1, 1, "fasta file with input sequences annotated with $okey library");
        $progress_str = sprintf("Annotating %*d %-*s sequences ", length($in_nseq), scalar(@{$seqlist_HA{$okey}}), $ant_okey_width, $okey);
      }
      my $ant_outdir = $dir_tail . "/" . $dir_tail . "." . $okey;
      push(@okey_ant_used_A, $okey);
      push(@ant_outdir_A, $ant_outdir);
      push(@mdl_file_A, $ant_outdir . "/" . $dir_tail . "." . $okey . ".vadr.mdl");
      push(@alc_file_A, $ant_outdir . "/" . $dir_tail . "." . $okey . ".vadr.alc");
      push(@log_file_A, $ant_outdir . "/" . $dir_tail . "." . $okey . ".vadr.log");
      $mkey_opt2use = "--mkey " . mkey_from_opts($okey, $okey_opts_H{$okey});
      $cmd = $execs_H{"v-annotate.pl"} . " $mkey_opt2use --mdir $okey_mdir_H{$okey} $okey_opts_H{$okey} $keep_opt $okey_fa_file $ant_outdir";
      if(! $do_verbose) { $cmd .= " > /dev/null"; }
      my $start_secs = ofile_OutputProgressPrior($progress_str, $progress_w, $FH_HR->{"log"}, *STDOUT);
      utl_RunCommand($cmd, opt_Get("-v", \%opt_HH), 0, $FH_HR);
      ofile_OutputProgressComplete($start_secs, undef, $log_FH, *STDOUT);
    }
  }
}

#################################
# Output tabular cls_only summary
#################################

if($do_clsonly) {
  $start_secs = ofile_OutputProgressPrior("Generating tabular output", $progress_w, $log_FH, *STDOUT);

  # create the @data_lib_AA
  my $okey_idx = 1;
  my $mdl_idx = 1;

  # open files for writing
  ofile_OpenAndAddFileToOutputInfo(\%ofile_info_HH, "lib", $out_root . ".lib", 1, 1, "per-model library tabular summary file");
  my @head_lib_AA = ();
  my @data_lib_AA = ();
  my @clj_lib_A   = ();
  @{$head_lib_AA[0]} = ("",    "options", "model", "num");
  @{$head_lib_AA[1]} = ("idx", "key",     "key",   "seqs");
  @clj_lib_A         = (1,     1,         1,       0);
  
  foreach $okey (@okey_A) {
    my $nseq2print = (defined $okey_ct_H{$okey}) ? $okey_ct_H{$okey} : 0;
    if(scalar(@okey_A) == 1) { # we didn't run clsonly mode, set nseq to '-'
      $nseq2print = "-";
    }
    push(@data_lib_AA, [$okey_idx, $okey, $okey_mkey_H{$okey}, $nseq2print]);
    $okey_idx++;
  }
  ofile_TableHumanOutput(\@data_lib_AA, \@head_lib_AA, \@clj_lib_A, undef, undef, "  ", "-", "#", "#", "", 0, $FH_HR->{"lib"}, undef, $FH_HR);
  ofile_OutputProgressComplete($start_secs, undef, $log_FH, *STDOUT);
}

###########################################################
# With -m, output files that combine all libraries' output
###########################################################
my @unmatched_str_A = (); # lines about sequences that matched no library to output to log, filled by output_combined_files()
if($do_multi) { 
  $start_secs = ofile_OutputProgressPrior("Generating combined output files", $progress_w, $log_FH, *STDOUT);
  output_combined_files(\@seq_name_A, \%seq_len_H, \@okey_ant_used_A, \@ant_outdir_A, \%seq_exc_okey_H, $dir_tail, $out_root, $in_sqfile, \@unmatched_str_A, \%opt_HH, \%ofile_info_HH);
  ofile_OutputProgressComplete($start_secs, undef, $log_FH, *STDOUT);
}

###############################################
# Output lib, mdl and alc files, and conclude #
###############################################
output_lib_mdl_and_alc_files_and_remove_temp_files($in_nseq, $sample_nseq, $do_clsonly, \@okey_ant_used_A, \@mdl_file_A, \@alc_file_A, \@unmatched_str_A, \@to_remove_A, \%opt_HH, \%ofile_info_HH);

my $z = 0;
if($do_keep) {
  # with --keep leave the files where they are
  for($z = 0; $z < scalar(@okey_clsonly_used_A); $z++) {
    ofile_OutputString($FH_HR->{"log"}, 1, sprintf("# All %-*s library --cls_only  output files can be found in directory $clsonly_outdir_A[$z]\n", $okey_width, $okey_clsonly_used_A[$z]));
  }
  for($z = 0; $z < scalar(@clsfb_outdir_A); $z++) {
    ofile_OutputString($FH_HR->{"log"}, 1, sprintf("# All %-*s library HMM rescan output files can be found in directory $clsfb_outdir_A[$z]\n", $okey_width, $clsfb_okey_A[$z]));
  }
  for($z = 0; $z < scalar(@okey_ant_used_A); $z++) {
    ofile_OutputString($FH_HR->{"log"}, 1, sprintf("# All %-*s library annotation output files can be found in directory $ant_outdir_A[$z]\n", $ant_okey_width, $okey_ant_used_A[$z]));
  }
}
else {
  # --keep not used, move all files in *annotation* subdirectories into $dir and remove subdirs
  # remove clsonly directories
  for($z = 0; $z < scalar(@clsonly_outdir_A); $z++) {
    if((defined $clsonly_outdir_A[$z]) && ($clsonly_outdir_A[$z] ne "")) { 
      utl_RunCommand("rm $clsonly_outdir_A[$z]/*; rmdir $clsonly_outdir_A[$z]", opt_Get("-v", \%opt_HH), 0, $FH_HR);
    }
  }
  # remove HMM rescan directories
  for($z = 0; $z < scalar(@clsfb_outdir_A); $z++) {
    utl_RunCommand("rm $clsfb_outdir_A[$z]/*; rmdir $clsfb_outdir_A[$z]", opt_Get("-v", \%opt_HH), 0, $FH_HR);
  }
  for($z = 0; $z < scalar(@ant_outdir_A); $z++) {
    # parse the .log file to determine which output files we want to list
    parse_log_file_for_out_files($log_file_A[$z], $okey_ant_used_A[$z], $ant_okey_width, $FH_HR);
    if((defined $ant_outdir_A[$z]) && ($ant_outdir_A[$z] ne "")) { 
      utl_RunCommand("mv $ant_outdir_A[$z]/* ./$dir/; rmdir $ant_outdir_A[$z]", opt_Get("-v", \%opt_HH), 0, $FH_HR);
    }
    if($z < (scalar(@ant_outdir_A) - 1)) {
      ofile_OutputString($FH_HR->{"log"}, 1, "#\n");
    }
  }
}
if($n_okey_ant_used == 0) { # matches were found to zero libraries
  ofile_OutputString($FH_HR->{"log"}, 1, "#\n# Zero sequences matched a library so no annotations were performed.\n");
}

$total_seconds += ofile_SecondsSinceEpoch();
ofile_OutputConclusionAndCloseFilesOk($total_seconds, $dir, \%ofile_info_HH);


#################################################################
# Subroutine: parse_config_file
# Incept:     EPN, Thu Feb  6 18:13:40 2025
# 
# Purpose:    Parse the special v-scan.pl config file and store
#             the relevant info in 
# Arguments:
#  $config_file:          path to config file
#  $env_vadr_install_dir: path to replace $VADRINSTALLDIR with, can be undef (in which case we don't replace it)
#  $okey_AR:              REF to array of library option keys
#  $okey_mdir_HR:         REF to hash, key is okey, value is model directory for this okey, filled here
#  $okey_opts_HR:         REF to hash, key is okey, value is options string to use when annotation for this okey, filled here
#  $okey_mkey_HR:         REF to hash, key is okey, value is --mkey used for annotation, filled here
#  $opt_HHR:              REF to 2D hash of option values, see top of sqp_opts.pm for description
#  $FH_HR:                REF to hash of file handles
#
# Returns:  void
#           
# Dies:     if problem parsing config file
#
#################################################################
sub parse_config_file { 
  my $sub_name = "parse_config_file"; 
  my $nargs_exp = 8;
  if(scalar(@_) != $nargs_exp) { die "ERROR $sub_name entered with wrong number of input args"; }

  my ($config_file, $env_vadr_install_dir, $okey_AR, $okey_mdir_HR, $okey_opts_HR, $okey_mkey_HR, $opt_HHR, $FH_HR) = (@_);

  open(CONFIG, $config_file) || ofile_FileOpenFailure($config_file, $sub_name, $!, "reading", $FH_HR);

  my $line;
  my ($okey, $mdir, $opts);
  while($line = <CONFIG>) {
    chomp $line;
    if(($line =~ m/\w/) && ($line !~ m/^\#/)) {
      my @el_A = split(/\s+/, $line);
      if(scalar(@el_A) < 2) {
        ofile_FAIL("ERROR all non-comment lines should include at least two white space delimited fields: <outkey> <modeldir>\nread line:\n$line", 1, $FH_HR);
      }
      my ($okey, $mdir) = ($el_A[0], $el_A[1]);
      if(defined $env_vadr_install_dir) { # replace $VADRINSTALLDIR with passed in $env_vadr_install_dir (if defined)
        $mdir =~ s/\$VADRINSTALLDIR/$env_vadr_install_dir/g;
      }
      my $opts = "";
      for(my $i = 2; $i < scalar(@el_A); $i++) {
        if($opts ne "") { $opts .= " "; }
        my $toadd = $el_A[$i];
        $toadd =~ s/\$MDIR/$mdir/g;
        $opts .= $toadd;
      }
      if(defined $okey_mdir_H{$okey}) {
        ofile_FAIL("ERROR read output model key $okey twice in config file", 1, $FH_HR);
      }
      push(@{$okey_AR}, $okey);
      $okey_mdir_HR->{$okey} = $mdir;
      $okey_opts_HR->{$okey} = $opts;
      $okey_mkey_HR->{$okey}  = mkey_from_opts($okey, $opts);
    }
  }
  close(CONFIG);

  # make sure all %{$okey_mkey_HR} values are valid mkeys (with model directories defined in %{$okey_mdir_H})
  foreach $okey (@{$okey_AR}) {
    if(! defined $okey_mdir_HR->{($okey_mkey_HR->{$okey})}) {
      ofile_FAIL("ERROR, in config file for okey $okey, options string includes --mkey $okey_mkey_HR->{$okey}\nbut $okey_mkey_HR->{$okey} does not have an entry in the config file.", 1, $FH_HR);
    }
  }

  return;
}

#################################################################
# Subroutine: parse_sqc_clsonly_file
# Incept:     EPN, Thu Feb  6 18:42:47 2025
# 
# Purpose:    Parse the .sqc file output from v-annotate.pl --cls_only
#
# Arguments:
#  $sqc_file:         name of sqc file to parse
#  $okey:             options key (e.g. flu) that this sqc file pertains to
#  $other_okey_AR:    REF to array of other option keys that use this library
#                     e.g. if $okey is 'flavi', @{$other_okey_AR} might be ('dengue', 'hcv')
#  $okey2skip_ant_HR: REF to hash, key is okey, value is '1' if we should not annotate
#                     seqs matching this okey, else '0'
#  $seq_HR:           REF to hash of sequence names, key is seq name, value is 1, to fill here
#  $seq_AR:           REF to array of sequence names, to fill here
#  $seq_okey_HR:      REF to hash, key is sequence name, value is winning mkey, to fill here
#  $seq_mdl_HR:       REF to hash, key is sequence name, value is winning model, to fill here
#  $seq_sc_HR:        REF to hash, key is sequence name, value is winning score, to fill here
#  $seq_exc_okey_HR:  REF to hash, key is sequence name, value is okey of first library that
#                     sequence PASSed in but that is excluded from annotation, to fill here
#  $opt_HHR:          REF to 2D hash of option values, see top of sqp_opts.pm for description
#  $FH_HR:            REF to hash of file handles
#
# Returns:  void
#           
# Dies:     if problem parsing sqc file
#
#################################################################
sub parse_sqc_clsonly_file { 
  my $sub_name = "parse_sqc_clsonly_file"; 
  my $nargs_exp = 12;
  if(scalar(@_) != $nargs_exp) { die "ERROR $sub_name entered with wrong number of input args"; }

  my ($sqc_file, $okey, $other_okey_AR, $okey2skip_ant_HR, $seq_HR, $seq_AR, $seq_okey_HR, $seq_mdl_HR, $seq_sc_HR, $seq_exc_okey_HR, $opt_HHR, $FH_HR) = (@_);

  my $do_lone  = opt_Get("--lone", $opt_HHR);
  my $do_first = opt_Get("--first", $opt_HHR);

  open(SQC, $sqc_file) || ofile_FileOpenFailure($sqc_file, $sub_name, $!, "reading", $FH_HR);

  #seq  seq                               seq                             sub                     seq  mdl         num                       sub     score  diff/  seq   
  #idx  name                              len  p/f   ant  model1    grp1  grp1    score  sc/nt    cov  cov  bias  hits  str  model2    grp2  grp2     diff     nt  alerts
  #---  -----------------------------  ------  ----  ---  --------  ----  ----  -------  -----  -----  ---  ----  ----  ---  --------  ----  ----  -------  -----  ------
  #1     gi|1205299962|gb|MF147925.1|     1765  FAIL  no   -         -     -           -      -      -    -     -     -    _  -         -     -           -      -  NO_ANNOTATION(noannotn)
  #10    KY654518                        15277  PASS  no   KY654518  RSV   A     28567.0  1.861  1.005    -     -     2    +  MZ516105  RSV   B     16488.0  0.791  -     
  while(my $line = <SQC>) { 
    if($line !~ m/^\#/) {
      my @el_A = split(/\s+/, $line);
      if(scalar(@el_A) != 21) { 
        ofile_FAIL("ERROR problem parsing sqc file $sqc_file", 1, $FH_HR);
      }
      my ($seqname, $pf, $mdl, $grp, $subgrp, $score) = ($el_A[1], $el_A[3], $el_A[5], $el_A[6], $el_A[7], $el_A[8]);
      my $okey2use = $okey2skip_ant_HR->{$okey} ? undef : $okey;
      my $mdl2use = $mdl;
      if(defined $other_okey_AR) {
        my @matching_other_okey_A = (); # array of other okeys that match to current model
        find_matching_okeys($other_okey_AR, $mdl, $grp, $subgrp, \@matching_other_okey_A);
        if(scalar(@matching_other_okey_A) > 1) {
          my $fail_str = "ERROR, in $sub_name, hit from line:\n$line\nmatches multiple alternative option keys:\n";
          foreach my $matching_other_okey (@matching_other_okey_A) { $fail_str .= $matching_other_okey . "\n"; }
          ofile_FAIL($fail_str, 1, $FH_HR);
        }
        elsif(scalar(@matching_other_okey_A) == 1) {
          if(! $okey2skip_ant_HR->{$matching_other_okey_A[0]}) { 
            $okey2use = $matching_other_okey_A[0];
          }
        }
      }
      if(! defined $seq_HR->{$seqname}) {
        push(@seq_A, $seqname);
        $seq_HR->{$seqname} = 1;
      }
      if($el_A[3] eq "PASS") {
        my $keep_flag = 1;
        if(defined $seq_okey_HR->{$seqname}) {
          # this sequence already matched a model for a different $okey
          # we either:
          # 1) die with error message
          # 2) figure out best okey for this sequence
          #    either first okey seen, or okey that gave top scoring hit
          if($do_lone) {
            ofile_FAIL("ERROR sequence $seqname matched to two libraries: $seq_okey_HR->{$seqname} and $okey, omit --lone to allow this", 1, $FH_HR);
          }
          if($do_first) {
            $keep_flag = 0; # keep existing value in $seq_okey_HR->{$seqname}
          }
          else {
            # does it score better? it has to be better by at least 1
            # this means if you have identical models in multiple libraries,
            # list the library that you prefer to use earliest in the config file
            $keep_flag = (($score-1.) > $seq_sc_HR->{$seqname}) ? 1 : 0;
          }
        }
        if(($keep_flag) && (defined $okey2use)) {
          $seq_okey_HR->{$seqname} = $okey2use;
          $seq_mdl_HR->{$seqname}  = $mdl;
          $seq_sc_HR->{$seqname}   = $score;
          #printf("seq_okey_HR->{$seqname}: $seq_okey_HR->{$seqname}\n");
          #printf("seq_mdl_HR->{$seqname}:  $seq_mdl_HR->{$seqname}\n");
          #printf("seq_sc_HR->{$seqname}:   $seq_sc_HR->{$seqname}\n");
        }
        if((! defined $okey2use) && (! defined $seq_exc_okey_HR->{$seqname})) { 
          # sequence matched a library we will not annotate with (due to --only or --skip),
          # keep track of this so we can report it if it doesn't match any other library
          $seq_exc_okey_HR->{$seqname} = $okey;
        }
      }
    }
  }
  close(SQC);

  return;
}

#################################################################
# Subroutine: output_lib_mdl_and_alc_files_and_remove_temp_files()
# Incept:     EPN, Mon Feb 10 14:13:25 2025
#             based on v-annotate.pl:output_mdl_and_alc_files_and_remove_temp_files()
# Purpose:    Output the lib file and then for any library
#             with at least one sequence annotated, output the
#             mdl and alc files, then remove all files
#             in (@{$to_remove_A}), unless --keep. 
#
# Arguments:
#  $in_nseq;           number of sequences in input file
#  $sample_nseq:       number of sequences sampled
#  $do_clsonly:        '1' if we ran the classification stage, '0' if we skipped it
#  $okey_ant_used_AR:  ref to array of option keys we want to output .mdl and .alc files for
#  $mdl_file_AR:       ref to array of .mdl files to output
#  $alc_file_AR:       ref to array of .alc files to output
#  $unmatched_str_AR:  ref to array of lines about sequences that matched no library to output, can be empty
#  $to_remove_AR:      ref to array of files to remove
#  $opt_HHR:           ref to 2D hash of option values, see top of sqp_opts.pm for description
#  $ofile_info_HHR:    ref to 2D hash of output file information, added to here
#             
# Returns:  void
#
#################################################################
sub output_lib_mdl_and_alc_files_and_remove_temp_files { 
  my $sub_name = "output_lib_mdl_and_alc_files_and_remove_temp_files";
  my $nargs_exp = 10;
  if(scalar(@_) != $nargs_exp) { die "ERROR $sub_name entered with wrong number of input args"; }

  my ($in_nseq, $sample_nseq, $do_clsonly, $okey_ant_used_AR, $mdl_file_AR, $alc_file_AR, $unmatched_str_AR, $to_remove_AR, $opt_HHR, $ofile_info_HHR) = (@_);

  # close the file we may output to stdout and the log
  if($do_clsonly) {
    close($ofile_info_HHR->{"FH"}{"lib"});
  }
  
  my $FH_HR     = $ofile_info_HH{"FH"};
  my $do_multi  = opt_Get("-m", $opt_HHR);
  my $do_all    = ($do_multi || opt_Get("--all", $opt_HHR)) ? 1 : 0;
  my $do_sample = ($do_all) ? 0 : 1;
  my $sum_str   = "";

  # only output the lib file if -m was used 
  my @conclude_A = ();
  my @file_A = ();
  my ($okey, $mdl_file, $alc_file) = (undef, undef, undef);
  my $n_okey = scalar(@{$okey_ant_used_AR});
  if(($do_multi) && ($do_clsonly)) { 
    if(($do_sample) && ($sample_nseq < $in_nseq)) {
      $sum_str = sprintf("# Summary of seqs matching each library (only %d of %d seqs scanned):", $sample_nseq, $in_nseq);
    }
    else {
      $sum_str = "# Summary of sequences matching each library:";
    }
    
    if($n_okey != scalar(@{$mdl_file_AR})) {
      ofile_FAIL("ERROR, in $sub_name, unexpected number of mdl files", 1, $FH_HR);
    }
    if(scalar(@{$mdl_file_AR}) != (scalar(@{$alc_file_AR}))) {
      ofile_FAIL("ERROR, in $sub_name, number of mdl and alc files differ", 1, $FH_HR);
    }
    
    push(@conclude_A, "#");
    push(@conclude_A, $sum_str);
    push(@conclude_A, "#");
    utl_FileLinesToArray($ofile_info_HHR->{"fullpath"}{"lib"}, 1, \@file_A, $FH_HR);
    push(@conclude_A, @file_A);
    push(@conclude_A, "#");
  } # end of 'if(($do_multi) && ($do_clsonly))'

  # report sequences that matched no library (only possible with -m)
  if(scalar(@{$unmatched_str_AR}) > 0) { 
    push(@conclude_A, @{$unmatched_str_AR});
    push(@conclude_A, "#");
  }

  # for each model we ran v-annotate.pl for, output the mdl and alc files
  for(my $m = 0; $m < $n_okey; $m++) {
    $okey     = $okey_ant_used_AR->[$m];
    $mdl_file = $mdl_file_AR->[$m];
    $alc_file = $alc_file_AR->[$m];

    push(@conclude_A, "#");
    push(@conclude_A, "# Summary of sequences matching $okey:");
    push(@conclude_A, "#");

    @file_A = ();
    utl_FileLinesToArray($mdl_file, 1, \@file_A, $FH_HR);
    push(@conclude_A, @file_A);
    push(@conclude_A, "#");

    @file_A = ();
    utl_FileLinesToArray($alc_file, 1, \@file_A, $FH_HR);
    if(scalar(@file_A == 3)) {
      push(@conclude_A, "# Zero alerts reported for seqs matching $okey.");
    }
    else {
      push(@conclude_A, "# Summary of reported alerts for seqs matching $okey:");
      push(@conclude_A, "#");
      push(@conclude_A, @file_A);
    }
    push(@conclude_A, "#");
  }

  foreach my $line (@conclude_A) { 
    ofile_OutputString($FH_HR->{"log"}, 1, $line . "\n");
  }
  
  # remove unwanted files, unless --keep
  if(! opt_Get("--keep", $opt_HHR)) { 
    my @to_actually_remove_A = (); # sanity check: make sure the files we're about to remove actually exist
    my %to_actually_remove_H = (); # sanity check: to make sure we don't try to delete 
    foreach my $to_remove_file (@to_remove_A) { 
      if((defined $to_remove_file) && (-e $to_remove_file) && (! defined $to_actually_remove_H{$to_remove_file})) { 
        push(@to_actually_remove_A, $to_remove_file); 
        $to_actually_remove_H{$to_remove_file} = 1; 
      }
    }
    utl_FileRemoveList(\@to_actually_remove_A, $sub_name, $opt_HHR, $FH_HR);
  }

  return;
}

#################################################################
# Subroutine:  only_skip_options()
# Incept:      EPN, Wed Feb 12 10:48:27 2025
#
# Purpose:    Handle the --only and --skip options by 
#             parsing their strings, determining if they are valid
#             and updating the @{$okey_AR}, and %{$other_okey_HAR}
#             data structures.
#
# Arguments: 
#  $okey_AR:              ref to array of all okeys read from config file, not modified here
#  $other_okey_HAR:       ref to hash of arrays, key is $okey, value is
#                         array of all $okey2 != $okey for which
#                         $okey_mkey_HR{$okey2} = $okey. For example
#                         if $okey is "flavi", $other_okey_HAR->{"flavi"}
#                         could be ("dengue", "hcv").
#  $okey2skip_clsonly_HR: ref to hash with value = 1 if we should skip this okey
#                         for --clsonly stage, 0 if not, filled here
#  $okey2skip_ant_HR:     ref to hash with value = 1 if we should skip this okey
#                         for --clsonly stage, 0 if not, filled here

#  $opt_HHR:        REF to 2D hash of option values
#
# Returns:    void
#
# Dies:       if --only or --skip option strings are invalid
#
#################################################################
sub only_skip_options { 
  my $sub_name = "only_skip_options()"; 
  my $nargs_exp = 5;
  if(scalar(@_) != $nargs_exp) { die "ERROR $sub_name entered with wrong number of input args"; }
  
  my ($okey_AR, $other_okey_HAR, $okey2skip_clsonly_HR, $okey2skip_ant_HR, $opt_HHR) = @_;
  
  my @only_A = ();  # array of values in --only arg
  my @skip_A = ();  # array of values in --skip arg
  my %only_H = ();  # 'exists' hash for values in --only arg
  my %skip_H = ();  # 'exists' hash for values in --skip arg
  my @new_okey_A        = (); # new array of mkeys we will replace @{$mkey_AR} with before returning
  my %new_other_okey_HA = (); # new hash we will replace %{$other_okey_HAR} with before returning
  my %okey_exists_H     = ();
  my %new_okey_exists_H = ();

  foreach my $okey (@{$okey_AR}) {
    $okey_exists_H{$okey} = 1;
  }

  my $die_str = "";
  if(opt_IsUsed("--only", $opt_HHR)) { 
    @only_A = split(",", opt_Get("--only", $opt_HHR));
    foreach my $only_okey (@only_A) {
      $only_H{$only_okey} = 1;
      if(! defined $okey_exists_H{$only_okey}) {
        $die_str .= "\t$only_okey specified in --only option but not listed in config file\n";
      }
    }
    foreach my $okey (@{$okey_AR}) {
      $okey2skip_clsonly_HR->{$okey} = (defined $only_H{$okey}) ? 0 : 1;
      $okey2skip_ant_HR->{$okey}     = (defined $only_H{$okey}) ? 0 : 1;
    }
  }
  if(opt_IsUsed("--skip", $opt_HHR)) { 
    if(scalar(@only_A) != 0) {
      # this should have been enforced by opt_ValidateSet() 
      ofile_FAIL("ERROR, in $sub_name, --only and --skip both used, pick one", 1, $FH_HR);
    }
    @skip_A = split(",", opt_Get("--skip", $opt_HHR));
    foreach my $skip_okey (@skip_A) {
      $skip_H{$skip_okey} = 1;
      if(! defined $okey_exists_H{$skip_okey}) {
        $die_str .= "\t$skip_okey specified in --skip option but not listed in config file\n";
      }
    }
    foreach my $okey (@{$okey_AR}) {
      $okey2skip_clsonly_HR->{$okey} = (defined $skip_H{$okey}) ? 1 : 0;
      $okey2skip_ant_HR->{$okey}     = (defined $skip_H{$okey}) ? 1 : 0;
    }
  }

  # now go back and potentially update okey2skip_clsonly_HR by
  # switching okeys that are to be skipped to *not* be skipped
  # if they are the mkey for another okey that is not skipped
  # e.g. if --only norovirus is used, then okey2skip_clsonly_HR->{"calici"}
  # may be '1', but we want to change it to '0' so that calici
  # gets run in clsonly mode. We don't modify okey2skip_ant_HR
  # values because we still don't want to annotate calici matches
  # (only norovirus matches).
  foreach my $okey (@okey_A) {
    if($okey2skip_clsonly_HR->{$okey}) { 
      if(defined $other_okey_HAR->{$okey}) {
        foreach my $other_okey (@{$other_okey_HAR->{$okey}}) {
          if(! $okey2skip_clsonly_HR->{$other_okey}) {
            $okey2skip_clsonly_HR->{$okey} = 0;
          }
        }
      }
    }
  }
        
  if($die_str ne "") {
    ofile_FAIL("ERROR, in $sub_name:\n$die_str\n", 1, $FH_HR);
  }

  return;
}

#################################################################
# Subroutine:  list_options()
# Incept:      EPN, Wed Feb 19 16:50:35 2025
#
# Purpose:    Handle the --l_* options by printing out information
#             on the libraries and exiting.
#
# Arguments: 
#  $config_file:    path to config file
#  $okey_AR:        REF to array of all mkeys read from config file, modified here
#  $okey_mdir_HR:   REF to hash of directories for each output key, modified here
#  $okey_opts_HR:   REF to hash of options for each output key, modified here
#  $okey_mkey_HR:   REF to hash of mkeys for each output key, modified here
#  $okey_installed_HR: REF to hash, value is '1' if library for output key is installed
#  $other_okey_HAR: REF to hash of arrays, key is $okey, value is
#                   array of all $okey2 != $okey for which
#                   $okey_mkey_HR{$okey2} = $okey. For example
#                   if $okey is "flavi", $other_okey_HAR->{"flavi"}
#                   could be ("dengue", "hcv").
#  $pkgname:        package name
#  $version:        version
#  $releasedate:    release date for the package
#  $opt_HHR:        REF to 2D hash of option values
#
# Returns:    void
#
# Dies:       if --only or --skip option strings are invalid
#
#################################################################
sub list_options { 

  my $sub_name = "list_options()"; 
  my $nargs_exp = 11;
  if(scalar(@_) != $nargs_exp) { die "ERROR $sub_name entered with wrong number of input args"; }
  
  my ($config_file, $okey_AR, $okey_mdir_HR, $okey_opts_HR, $okey_mkey_HR, $okey_installed_HR, $other_okey_HAR, $pkgname, $version, $releasedate, $opt_HHR) = @_;

  my $div_line = utl_StringMonoChar(60, "#", undef) . "\n";
  my $fail_str = "";
  
  print $div_line;
  print "#\n";
  print "# $pkgname $version ($releasedate)\n";
  print "#\n";
  print "# config file: $config_file\n";
  print "#\n";

  my $do_lib = opt_IsUsed("--l_lib", $opt_HHR) ? 1 : 0;
  my $out_lib = undef;
  my $okey = undef;

  # if --l_lib doesn't exist, exit
  if($do_lib)  {
    $out_lib = opt_Get("--l_lib", $opt_HHR);
    if(! defined $okey_mdir_HR->{$out_lib}) {
      my $die_str = "ERROR, library key $out_lib specified with --l_lib does not exist in config file.\nExisting library keys are:\n";
      foreach $okey (@{$okey_AR}) {
        $die_str .= "\t$okey\n";
      }
      die $die_str;
    }
  }
    
  my @head_AA = ();
  my @data_AA = ();
  my @clj_A   = ();

  # model dir table:
  if(opt_IsUsed("--l_all", $opt_HHR) ||
     opt_IsUsed("--l_dir", $opt_HHR) || 
     opt_IsUsed("--l_lib", $opt_HHR)) { 
    if($do_lib) { 
      ;
    }
    else { 
      print("# Model library directory information:\n#\n");
    }

    @{$head_AA[0]} = ("options key", "model key", "model dir");
    @clj_A         = (1,             1,           1);
    my $any_uninstalled = 0;
    foreach my $okey (@{$okey_AR}) {
      if((! $do_lib) || ($okey eq $out_lib)) { 
        my $mkey = mkey_from_opts($okey, $okey_opts_HR->{$okey});
        if($mkey eq $okey) { $mkey = "\""; }
        my $mdir2print = $okey_mdir_HR->{$okey};
        if(! $okey_installed_HR->{$okey}) { 
          $mdir2print .= " [NOT INSTALLED]";
          $any_uninstalled = 1;
        }
        push(@data_AA, [$okey, $mkey, $mdir2print]);
      }
    }
    ofile_TableHumanOutput(\@data_AA, \@head_AA, \@clj_A, undef, undef, "  ", "-", "#", "#", "", 0, *STDOUT, undef, undef);
    print("#\n");
    if($any_uninstalled) { 
      print("# [NOT INSTALLED]: model info file <model dir>/<model key>.minfo does not exist or is empty,\n");
      print("#                  v-scan.pl will skip this library\n");
      print("#\n");
    }
  }

  # model options table:
  if(opt_IsUsed("--l_all", $opt_HHR) ||
     opt_IsUsed("--l_opt", $opt_HHR) ||
     opt_IsUsed("--l_lib", $opt_HHR)) { 
    if($do_lib) { 
      ;
    }
    else {
      print("# Options information:\n#\n");
    }

    @data_AA = ();
    @{$head_AA[0]} = ("options key", "v-annotate.pl options");
    @clj_A         = (1,     1);
    foreach my $okey (@{$okey_AR}) {
      if((! $do_lib) || ($okey eq $out_lib)) { 
        push(@data_AA, [$okey, $okey_opts_HR->{$okey}]);
      }
    }
    ofile_TableHumanOutput(\@data_AA, \@head_AA, \@clj_A, undef, undef, "  ", "-", "#", "#", "", 0, *STDOUT, undef, undef);
    print("#\n");
  }

  # models table
  my @reqd_mdl_keys_A = ("name", "length");
  if(opt_IsUsed("--l_all", $opt_HHR) ||
     opt_IsUsed("--l_mdl", $opt_HHR) ||
     opt_IsUsed("--l_lib", $opt_HHR)) { 
    if($do_lib) { 
      ;
    }
    else {
      print("# List of models in each library:\n#\n");
    }

    @data_AA = ();
    @{$head_AA[0]} = ("idx", "model key", "options key", "model name", "length", "group", "subgroup");
    @clj_A         = (0,     1,           1,             1,            0,        1,       1);
    my @reqd_ftr_keys_A = ("type", "coords");
    my $minfo_file = undef;
    my @mdl_info_AH = ();
    my %ftr_info_HAH = ();
    my $mkey_idx = 0;
    my @matching_other_okey_A = (); # array of other okeys that match to current model
    my $printed_header = 0;
    my $printed_aln_file_note = 0; # set to 1 if >= 1 model's group or subgroup is read from an alignment file
    for(my $k = 0; $k < scalar(@{$okey_AR}); $k++) {
      my $okey = $okey_AR->[$k];
      my $mkey = $okey_mkey_HR->{$okey};
      my $orig_okey = $okey;
      # will we output data for this library?
      if(((! $do_lib) && ($okey eq $mkey)) ||
          (( $do_lib) && ($okey eq $out_lib))) { 
        if((! $do_lib) && ($printed_header)) { push(@data_AA, []); } # blank line
        $printed_header = 1;
        $mkey_idx++;
        if(! $okey_installed_HR->{$okey}) { 
          # library not installed, we can't list its models
          push(@data_AA, [sprintf("%d.-", ($do_lib ? 1 : $mkey_idx)), $mkey, (($okey eq $mkey) ? "\"" : $okey), "[NOT INSTALLED]", "-", "-", "-"]);
          next;
        }
        $minfo_file = $okey_mdir_HR->{$okey} . "/" . $mkey . ".minfo";
        @mdl_info_AH = ();
        %ftr_info_HAH = ();
        utl_FileValidateExistsAndNonEmpty($minfo_file, "$okey model info file", undef, 1, undef);
        vdr_ModelInfoFileParse($minfo_file, \@reqd_mdl_keys_A, \@reqd_ftr_keys_A, \@mdl_info_AH, \%ftr_info_HAH, undef);
        my $nmdl = scalar(@mdl_info_AH);
        for(my $m = 0; $m < $nmdl; $m++) {
          $okey = $orig_okey;
          @matching_other_okey_A = ();
          my ($grp, $subgrp, $grp_aln_file, $subgrp_aln_file) = model_info_group_and_subgroup(\%{$mdl_info_AH[$m]});
          find_matching_okeys((((defined $out_lib) && ($okey eq $out_lib)) ?
                                $other_okey_HAR->{$mkey} : $other_okey_HAR->{$okey}),
                              $mdl_info_AH[$m]{"name"}, $grp, $subgrp,
                              \@matching_other_okey_A);
          if(scalar(@matching_other_okey_A) == 1) {
            $okey = $matching_other_okey_A[0];
          }
          elsif(scalar(@matching_other_okey_A) == 0) {
            $okey = "\"";
          }
          else {
            $okey = "";
            my $fail_str = "$okey model " . $mdl_info_AH[$m]{"name"} . " matches multiple alternative option keys:\n";
            foreach my $matching_other_okey (@matching_other_okey_A) {
              $okey .= $matching_other_okey . ",";
              $fail_str .= $matching_other_okey . "\n";
            }
            $okey =~ s/\,$/\*/; # remove last comma, replace with '*'
          }
          push(@data_AA,
               [(sprintf("%d.%d", ($do_lib ? 1 : $mkey_idx), ($m+1))), 
                $mkey, 
                ($okey eq $mkey) ? "\"" : $okey, 
                $mdl_info_AH[$m]{"name"},
                $mdl_info_AH[$m]{"length"},
                ((defined $grp_aln_file)    ? "[from $grp_aln_file]"    : ((defined $grp)    ? $grp    : "-")),
                ((defined $subgrp_aln_file) ? "[from $subgrp_aln_file]" : ((defined $subgrp) ? $subgrp : "-"))]);
          if((defined $grp_aln_file) || (defined $subgrp_aln_file)) { $printed_aln_file_note = 1; }
        } # end of for($m = 0; $m < $nmdl; $m++)
      }
    }
    ofile_TableHumanOutput(\@data_AA, \@head_AA, \@clj_A, undef, undef, "  ", "-", "#", "#", "", 0, *STDOUT, undef, undef);
    if($printed_aln_file_note) { 
      print("#\n# [from <file>]: group/subgroup is assigned to each sequence from its nearest neighbor\n# in alignment file <file> in the model directory (see documentation/nn-classification.md)\n");
    }
  }

  if($fail_str ne "") {
    ofile_FAIL("ERROR in $sub_name:\n$fail_str", 1, undef);
  }
  return;
}

#################################################################
# Subroutine:  parse_log_file_for_out_files()
# Incept:      EPN, Thu Feb 20 13:30:54 2025
#
# Purpose:    Parse a log file and output the lines that list
#             the output files that were created.
#
# Arguments: 
#  $log_file:     path to config file
#  $FH_HR:        REF to hash of file handles
#
# Returns:    void
#
# Dies:       if there's a problem parsing the log file
#
#################################################################
sub parse_log_file_for_out_files { 
  my $sub_name = "parse_log_file_for_out_files";
  my $nargs_exp = 4;
  if(scalar(@_) != $nargs_exp) { die "ERROR $sub_name entered with wrong number of input args"; }

  my ($log_file, $okey, $okey_width, $FH_HR) = (@_);
  #
  # Zero alerts were reported.
  #
  # Output printed to screen saved in:                              vs-test.flu.vadr.log
  # List of executed commands saved in:                             vs-test.flu.vadr.cmd
  # List and description of all output files saved in:              vs-test.flu.vadr.filelist
  # esl-seqstat -a output for input fasta file saved in:            vs-test.flu.vadr.seqstat
  # 5 column feature table output for passing sequences saved in:   vs-test.flu.vadr.pass.tbl
  # 5 column feature table output for failing sequences saved in:   vs-test.flu.vadr.fail.tbl
  # list of passing sequences saved in:                             vs-test.flu.vadr.pass.list
  # list of failing sequences saved in:                             vs-test.flu.vadr.fail.list
  # list of alerts in the feature tables saved in:                  vs-test.flu.vadr.alt.list
  # alignment doctoring tabular summary file saved in:              vs-test.flu.vadr.dcr
  # replaced stretches of Ns summary file (-r) saved in:            vs-test.flu.vadr.rpn
  #
  # All output files created in directory ./vs-test/vs-test.flu/
  open(LOG, $log_file) || ofile_FileOpenFailure($log_file, $sub_name, $!, "reading", $FH_HR);

  my $print_flag = 0;
  my $did_print = 0;
  while(my $line = <LOG>) {
    chomp $line;
    if($line =~ m/^# Output printed to screen saved in/) {
      $print_flag = 1;
    }
    if(($print_flag) && ($line =~ m/^#\s*$/)) {
      $print_flag = 0;
    }
    if($print_flag) {
      $line =~ s/^# //;
      $line = sprintf("# %-*s library ", $okey_width, $okey) . lcfirst($line);
      ofile_OutputString($FH_HR->{"log"}, 1, $line . "\n");
      $did_print = 1;
    }
  }
  close(LOG);

  if(! $did_print) {
    ofile_FAIL("ERROR in $sub_name, unable to find any output files listed in $log_file\n", 1, $FH_HR);
  }
  return;
}

#################################################################
# Subroutine:  output_combined_files()
# Incept:      EPN, Fri Oct  2 2026 (w/Claude)
#
# Purpose:    With -m, output files that combine the per-library 
#             v-annotate.pl output for all libraries, with one entry
#             per input sequence, in input order:
#             <out>.vadr.slb:       per-sequence library assignment
#                                   and pass/fail status table
#             <out>.vadr.pass.tbl:  feature table for passing seqs
#             <out>.vadr.fail.tbl:  feature table for failing seqs
#             <out>.vadr.pass.list: list of passing seqs
#             <out>.vadr.fail.list: list of failing seqs
#             <out>.vadr.alt.list:  list of alerts in feature tables
#             <out>.vadr.pass.fa:   fasta file of passing seqs
#             <out>.vadr.fail.fa:   fasta file of failing seqs
#
#             Sequences that matched no library were not annotated.
#             They are reported here as failing, with the same
#             NO_ANNOTATION alert that v-annotate.pl reports for a
#             sequence with no significant similarity to any model,
#             but with an alert detail (inside []) that says why the
#             sequence matched no library (see %noannotn_detail_H),
#             and as NO-MATCH in the .slb file. Lines describing
#             them are added to @{$unmatched_str_AR} for the log.
#
# Arguments: 
#  $seq_name_AR:      REF to array of input sequence names, in input order
#  $seq_len_HR:       REF to hash of input sequence lengths, key is seq name
#  $okey_ant_used_AR: REF to array of okeys we annotated with
#  $ant_outdir_AR:    REF to array of v-annotate.pl output directories, one per okey in @{$okey_ant_used_AR}
#  $seq_exc_okey_HR:  REF to hash, key is seq name, value is okey of a library excluded from 
#                     annotation that the sequence matched, see parse_sqc_clsonly_file()
#  $dir_tail:         last directory in output directory path
#  $out_root:         root for output file names
#  $in_sqfile:        Bio::Easel::SqFile object for the input fasta file
#  $unmatched_str_AR: REF to array of lines to output to the log about sequences
#                     that matched no library, filled here
#  $opt_HHR:          REF to 2D hash of option values
#  $ofile_info_HHR:   REF to 2D hash of output file information, added to here
#
# Returns:    void
#
# Dies:       if a per-library output file cannot be parsed, or 
#             a sequence is annotated by more than one library, or
#             the feature table for an annotated sequence is not found
#
#################################################################
sub output_combined_files { 
  my $sub_name = "output_combined_files";
  my $nargs_exp = 11;
  if(scalar(@_) != $nargs_exp) { die "ERROR $sub_name entered with wrong number of input args"; }

  my ($seq_name_AR, $seq_len_HR, $okey_ant_used_AR, $ant_outdir_AR, $seq_exc_okey_HR, $dir_tail, $out_root, $in_sqfile, $unmatched_str_AR, $opt_HHR, $ofile_info_HHR) = (@_);

  my $FH_HR = $ofile_info_HHR->{"FH"};

  # the NO_ANNOTATION alert for sequences that matched no library, 
  # formatted as v-annotate.pl formats it in the .alt.list and .fail.tbl files
  my %alt_info_HH = ();
  vdr_AlertInfoInitialize(\%alt_info_HH, $FH_HR);
  my $noannotn_code  = "noannotn";
  my $noannotn_sdesc = $alt_info_HH{$noannotn_code}{"sdesc"};
  my $noannotn_ldesc = $alt_info_HH{$noannotn_code}{"ldesc"};

  # alert detail for each of the two reasons a sequence matched no library,
  # these strings appear inside [] at the end of the NO_ANNOTATION alert 
  # description in the combined .alt.list and .fail.tbl files; 
  # "nomatch": sequence had no PASSing hit in any model library
  # "excluded": sequence PASSed only in a model library excluded from annotation
  #             by --only or --skip, "<lib>" is replaced with that library's options key
  # do not include ':' or ';' characters, and keep these distinct from 
  # v-annotate.pl's own noannotn alert details so it is clear which program
  # wrote a NO_ANNOTATION row
  my %noannotn_detail_H = ("nomatch"  => "no match to any model library",
                           "excluded" => "only match was to excluded model library <lib>");

  # parse the per-library output files 
  my %seq_okey_H    = (); # key is seq name, value is okey it was annotated with
  my %seq_info_HA   = (); # key is seq name, value is array of [model, group, subgroup, p/f] from .sqa file
  my %seq_fatal_HA  = (); # key is seq name, value is array of fatal alert codes, from .alt file
  my %seq_altlist_H = (); # key is seq name, value is all lines for that seq from .alt.list file
  my %seq_tbl_H     = (); # key is seq name, value is feature table block for that seq from .pass.tbl or .fail.tbl file
  my $line;
  for(my $z = 0; $z < scalar(@{$okey_ant_used_AR}); $z++) { 
    my $okey = $okey_ant_used_AR->[$z];
    my $ant_root = $ant_outdir_AR->[$z] . "/" . $dir_tail . "." . $okey . ".vadr";

    # .sqa file: model, group, subgroup and pass/fail for each sequence annotated with this library
    my $sqa_file = $ant_root . ".sqa";
    open(IN, $sqa_file) || ofile_FileOpenFailure($sqa_file, $sub_name, $!, "reading", $FH_HR);
    while($line = <IN>) { 
      if($line !~ m/^\#/) { 
        my @el_A = split(/\s+/, $line);
        if(scalar(@el_A) < 8) { 
          ofile_FAIL("ERROR in $sub_name, unable to parse line of $sqa_file:\n$line", 1, $FH_HR);
        }
        my ($seq_name, $pf, $mdl, $grp, $subgrp) = ($el_A[1], $el_A[3], $el_A[5], $el_A[6], $el_A[7]);
        if(defined $seq_okey_H{$seq_name}) { 
          ofile_FAIL("ERROR in $sub_name, sequence $seq_name annotated with two libraries: $seq_okey_H{$seq_name} and $okey", 1, $FH_HR);
        }
        $seq_okey_H{$seq_name} = $okey;
        @{$seq_info_HA{$seq_name}} = ($mdl, $grp, $subgrp, $pf);
        @{$seq_fatal_HA{$seq_name}} = ();
        $seq_altlist_H{$seq_name} = "";
      }
    }
    close(IN);

    # .alt file: fatal alert codes for each sequence, in order, without duplicates
    my $alt_file = $ant_root . ".alt";
    if(-e $alt_file) { 
      my %seen_HH = (); 
      open(IN, $alt_file) || ofile_FileOpenFailure($alt_file, $sub_name, $!, "reading", $FH_HR);
      while($line = <IN>) { 
        if($line !~ m/^\#/) { 
          my @el_A = split(/\s+/, $line);
          if(scalar(@el_A) < 8) { 
            ofile_FAIL("ERROR in $sub_name, unable to parse line of $alt_file:\n$line", 1, $FH_HR);
          }
          my ($seq_name, $alt_code, $fail) = ($el_A[1], $el_A[6], $el_A[7]);
          if(($fail eq "yes") && (defined $seq_fatal_HA{$seq_name}) && (! defined $seen_HH{$seq_name}{$alt_code})) { 
            push(@{$seq_fatal_HA{$seq_name}}, $alt_code);
            $seen_HH{$seq_name}{$alt_code} = 1;
          }
        }
      }
      close(IN);
    }

    # .alt.list file: all lines for each sequence
    my $altlist_file = $ant_root . ".alt.list";
    if(-e $altlist_file) { 
      open(IN, $altlist_file) || ofile_FileOpenFailure($altlist_file, $sub_name, $!, "reading", $FH_HR);
      while($line = <IN>) { 
        if($line !~ m/^\#/) { 
          my ($seq_name) = split(/\t/, $line);
          if(! defined $seq_altlist_H{$seq_name}) { 
            ofile_FAIL("ERROR in $sub_name, sequence $seq_name in $altlist_file not in .sqa file", 1, $FH_HR);
          }
          $seq_altlist_H{$seq_name} .= $line;
        }
      }
      close(IN);
    }

    # .pass.tbl and .fail.tbl files: feature table block for each sequence
    foreach my $pf_sfx (".pass.tbl", ".fail.tbl") { 
      my $tbl_file = $ant_root . $pf_sfx;
      if(-e $tbl_file) { 
        my $seq_name = undef;
        open(IN, $tbl_file) || ofile_FileOpenFailure($tbl_file, $sub_name, $!, "reading", $FH_HR);
        while($line = <IN>) { 
          if($line =~ m/^\>Feature\s+(\S+)/) { 
            $seq_name = $1;
            if(defined $seq_tbl_H{$seq_name}) { 
              ofile_FAIL("ERROR in $sub_name, read feature table for sequence $seq_name twice", 1, $FH_HR);
            }
            $seq_tbl_H{$seq_name} = "";
          }
          if(! defined $seq_name) { 
            ofile_FAIL("ERROR in $sub_name, unable to parse first line of $tbl_file:\n$line", 1, $FH_HR);
          }
          $seq_tbl_H{$seq_name} .= $line;
        }
        close(IN);
      }
    }
  }

  # open the combined output files 
  ofile_OpenAndAddFileToOutputInfo($ofile_info_HHR, "comb_slb",       $out_root . ".slb",       1, 1, "per-sequence library and pass/fail status, all libraries");
  ofile_OpenAndAddFileToOutputInfo($ofile_info_HHR, "comb_pass_tbl",  $out_root . ".pass.tbl",  1, 1, "5 column feature table output for passing sequences, all libraries");
  ofile_OpenAndAddFileToOutputInfo($ofile_info_HHR, "comb_fail_tbl",  $out_root . ".fail.tbl",  1, 1, "5 column feature table output for failing sequences, all libraries");
  ofile_OpenAndAddFileToOutputInfo($ofile_info_HHR, "comb_pass_list", $out_root . ".pass.list", 1, 1, "list of passing sequences, all libraries");
  ofile_OpenAndAddFileToOutputInfo($ofile_info_HHR, "comb_fail_list", $out_root . ".fail.list", 1, 1, "list of failing sequences, all libraries");
  ofile_OpenAndAddFileToOutputInfo($ofile_info_HHR, "comb_alt_list",  $out_root . ".alt.list",  1, 1, "list of alerts in the feature tables, all libraries");
  my $pass_tbl_FH  = $FH_HR->{"comb_pass_tbl"};
  my $fail_tbl_FH  = $FH_HR->{"comb_fail_tbl"};
  my $pass_list_FH = $FH_HR->{"comb_pass_list"};
  my $fail_list_FH = $FH_HR->{"comb_fail_list"};
  my $alt_list_FH  = $FH_HR->{"comb_alt_list"};
  print $alt_list_FH "#sequence\tmodel\tfeature-type\tfeature-name\terror\tseq-coords\tmdl-coords\terror-description\n";

  # output one entry per input sequence, in input order
  my @head_AA = ();
  my @data_AA = ();
  @{$head_AA[0]} = ("seq", "seq",  "seq", "",        "",      "",    "sub", "",    "fatal");
  @{$head_AA[1]} = ("idx", "name", "len", "library", "model", "grp", "grp", "p/f", "alerts");
  my @clj_A      = (1,     1,      0,     1,         1,       1,     1,     1,     1);
  my @pass_A      = (); # names of passing sequences, in input order
  my @fail_A      = (); # names of failing sequences (including those that matched no library), in input order
  my @unmatched_A = (); # names of sequences that matched no library, in input order
  my %exc_okey_H  = (); # key is okey excluded from annotation that at least one unmatched seq matched
  my @exc_okey_A  = (); # okeys in %exc_okey_H, in order of first appearance
  my $n_exc       = 0;  # number of unmatched seqs that matched a library excluded from annotation
  my $seq_idx = 0;
  foreach my $seq_name (@{$seq_name_AR}) { 
    $seq_idx++;
    if(defined $seq_okey_H{$seq_name}) { 
      my ($mdl, $grp, $subgrp, $pf) = @{$seq_info_HA{$seq_name}};
      if(! defined $seq_tbl_H{$seq_name}) { 
        ofile_FAIL("ERROR in $sub_name, did not find feature table for sequence $seq_name", 1, $FH_HR);
      }
      if($pf eq "PASS") { 
        print $pass_tbl_FH  $seq_tbl_H{$seq_name};
        print $pass_list_FH $seq_name . "\n";
        push(@pass_A, $seq_name);
      }
      else { 
        print $fail_tbl_FH  $seq_tbl_H{$seq_name};
        print $fail_list_FH $seq_name . "\n";
        push(@fail_A, $seq_name);
      }
      print $alt_list_FH $seq_altlist_H{$seq_name};
      my $fatal_str = (scalar(@{$seq_fatal_HA{$seq_name}}) > 0) ? join(",", @{$seq_fatal_HA{$seq_name}}) : "-";
      push(@data_AA, [$seq_idx, $seq_name, $seq_len_HR->{$seq_name}, $seq_okey_H{$seq_name}, $mdl, $grp, $subgrp, $pf, $fatal_str]);
    }
    else { 
      # sequence matched no library, report it as failing with a NO_ANNOTATION alert 
      my $noannotn_detail = $noannotn_detail_H{"nomatch"};
      if(defined $seq_exc_okey_HR->{$seq_name}) { 
        $noannotn_detail = $noannotn_detail_H{"excluded"};
        $noannotn_detail =~ s/<lib>/$seq_exc_okey_HR->{$seq_name}/;
      }
      my $noannotn_edesc = $noannotn_ldesc . " [" . $noannotn_detail . "]";
      print $fail_tbl_FH  ">Feature $seq_name\n";
      print $fail_tbl_FH  "\nAdditional note(s) to submitter:\n";
      print $fail_tbl_FH  "ERROR: " . $noannotn_sdesc . ": (*sequence*) " . $noannotn_edesc . "; seq-coords:-; mdl-coords:-; mdl:-;\n";
      print $fail_list_FH $seq_name . "\n";
      print $alt_list_FH  $seq_name . "\t-\t-\t*sequence*\t" . $noannotn_sdesc . "\t-\t-\t" . $noannotn_edesc . "\n";
      push(@fail_A,      $seq_name);
      push(@unmatched_A, $seq_name);
      push(@data_AA, [$seq_idx, $seq_name, $seq_len_HR->{$seq_name}, "-", "-", "-", "-", "NO-MATCH", $noannotn_code]);
      if(defined $seq_exc_okey_HR->{$seq_name}) { 
        my $exc_okey = $seq_exc_okey_HR->{$seq_name};
        if(! defined $exc_okey_H{$exc_okey}) { 
          push(@exc_okey_A, $exc_okey);
          $exc_okey_H{$exc_okey} = 1;
        }
        $n_exc++;
      }
    }
  }
  ofile_TableHumanOutput(\@data_AA, \@head_AA, \@clj_A, undef, undef, "  ", "-", "#", "#", "", 0, $FH_HR->{"comb_slb"}, undef, $FH_HR);
  foreach my $key ("comb_slb", "comb_pass_tbl", "comb_fail_tbl", "comb_pass_list", "comb_fail_list", "comb_alt_list") { 
    close($FH_HR->{$key});
  }

  # fasta files, fetched from the input file, as v-annotate.pl does
  my $pass_fa_file = $out_root . ".pass.fa";
  my $fail_fa_file = $out_root . ".fail.fa";
  $in_sqfile->fetch_seqs_given_names(\@pass_A, 60, $pass_fa_file);
  $in_sqfile->fetch_seqs_given_names(\@fail_A, 60, $fail_fa_file);
  ofile_AddClosedFileToOutputInfo($ofile_info_HHR, "comb_pass_fa", $pass_fa_file, 1, 1, "fasta file with passing sequences, all libraries");
  ofile_AddClosedFileToOutputInfo($ofile_info_HHR, "comb_fail_fa", $fail_fa_file, 1, 1, "fasta file with failing sequences, all libraries");

  # lines for the log about sequences that matched no library
  my $n_unmatched = scalar(@unmatched_A);
  if($n_unmatched > 0) { 
    my $slb_file = $ofile_info_HHR->{"nodirpath"}{"comb_slb"};
    push(@{$unmatched_str_AR}, sprintf("# %d of %d sequence%s matched no model library and %s not annotated;", 
                                       $n_unmatched, scalar(@{$seq_name_AR}), (scalar(@{$seq_name_AR}) == 1) ? "" : "s", ($n_unmatched == 1) ? "was" : "were"));
    push(@{$unmatched_str_AR}, "# see $slb_file (listed as NO-MATCH) and the combined output files (listed as failing).");
    if($n_exc > 0) { 
      push(@{$unmatched_str_AR}, sprintf("# %d of these matched only a model library excluded by --only or --skip: %s", $n_exc, join(", ", @exc_okey_A)));
    }
  }

  return;
}

#################################################################
# Subroutine:  determine_installed_libraries()
# Incept:      EPN, Thu Sep 25 2026 (w/Claude)
#
# Purpose:    Determine which model libraries in the config file
#             are installed. A library is installed if the model
#             info file that v-annotate.pl will read,
#             <model dir>/<model key>.minfo, exists and is non-empty.
#             We check for that file instead of just the directory
#             because a directory can exist without the model files
#             (e.g. an incomplete or nested install).
#
# Arguments: 
#  $okey_AR:           REF to array of all okeys read from config file
#  $okey_mdir_HR:      REF to hash of model directories for each okey
#  $okey_mkey_HR:      REF to hash of mkeys for each okey
#  $okey_minfo_HR:     REF to hash of model info file paths for each okey, filled here
#  $okey_installed_HR: REF to hash, value is '1' if library for okey is installed,
#                      else '0', filled here
#
# Returns:    void
#
# Dies:       never
#
#################################################################
sub determine_installed_libraries {
  my $sub_name = "determine_installed_libraries";
  my $nargs_exp = 5;
  if(scalar(@_) != $nargs_exp) { die "ERROR $sub_name entered with wrong number of input args"; }

  my ($okey_AR, $okey_mdir_HR, $okey_mkey_HR, $okey_minfo_HR, $okey_installed_HR) = (@_);

  foreach my $okey (@{$okey_AR}) {
    $okey_minfo_HR->{$okey}     = $okey_mdir_HR->{$okey} . "/" . $okey_mkey_HR->{$okey} . ".minfo";
    $okey_installed_HR->{$okey} = (-s $okey_minfo_HR->{$okey}) ? 1 : 0;
  }

  return;
}

#################################################################
# Subroutine:  skip_uninstalled_libraries()
# Incept:      EPN, Thu Sep 25 2026 (w/Claude)
#
# Purpose:    Update the skip hashes so that any okey whose model
#             library is not installed is skipped in both the
#             --cls_only and annotation stages, and fill 
#             @{$warning_AR} with one warning per skipped library.
#             No warning is created for a library if all okeys
#             that use it were already skipped due to --only or
#             --skip.
#
# Arguments: 
#  $okey_AR:              REF to array of all okeys read from config file
#  $okey_mkey_HR:         REF to hash of mkeys for each okey
#  $okey_minfo_HR:        REF to hash of model info file paths for each okey
#  $okey_installed_HR:    REF to hash, value is '1' if library for okey is installed
#  $okey2skip_clsonly_HR: REF to hash with value = 1 if we should skip this okey
#                         for --clsonly stage, updated here
#  $okey2skip_ant_HR:     REF to hash with value = 1 if we should skip this okey
#                         for annotation stage, updated here
#  $warning_AR:           REF to array of warning strings, filled here
#  $opt_HHR:              REF to 2D hash of option values
#
# Returns:    void
#
# Dies:       if a library for an okey specified with --only is not installed
#             if the library for every okey that would be used is not installed
#
#################################################################
sub skip_uninstalled_libraries {
  my $sub_name = "skip_uninstalled_libraries";
  my $nargs_exp = 8;
  if(scalar(@_) != $nargs_exp) { die "ERROR $sub_name entered with wrong number of input args"; }

  my ($okey_AR, $okey_mkey_HR, $okey_minfo_HR, $okey_installed_HR, $okey2skip_clsonly_HR, $okey2skip_ant_HR, $warning_AR, $opt_HHR) = (@_);

  my $die_str = "";
  my @mkey_A = ();         # array of mkeys of libraries that are not installed, in config file order
  my %mkey_okey_HA = ();   # key is mkey, value is array of okeys that use it and were not already skipped
  my $nskipped = 0;        # number of okeys we skip here
  my $nremaining = 0;      # number of okeys we will annotate with after skipping

  my %only_H = ();
  if(opt_IsUsed("--only", $opt_HHR)) { 
    foreach my $only_okey (split(",", opt_Get("--only", $opt_HHR))) { 
      $only_H{$only_okey} = 1;
    }
  }

  foreach my $okey (@{$okey_AR}) {
    if(! $okey_installed_HR->{$okey}) { 
      my $mkey = $okey_mkey_HR->{$okey};
      if(! defined $mkey_okey_HA{$mkey}) { 
        @{$mkey_okey_HA{$mkey}} = ();
        push(@mkey_A, $mkey);
      }
      if(defined $only_H{$okey}) { 
        $die_str .= "\t$okey: model library $mkey is not installed, model info file $okey_minfo_HR->{$okey} does not exist or is empty\n";
      }
      if(! $okey2skip_ant_HR->{$okey}) { 
        push(@{$mkey_okey_HA{$mkey}}, $okey);
        $nskipped++;
      }
      $okey2skip_clsonly_HR->{$okey} = 1;
      $okey2skip_ant_HR->{$okey}     = 1;
    }
    elsif(! $okey2skip_ant_HR->{$okey}) { 
      $nremaining++;
    }
  }

  if($die_str ne "") { 
    ofile_FAIL("ERROR, model library(ies) for option key(s) specified with --only are not installed:\n$die_str", 1, undef);
  }
  if(($nskipped > 0) && ($nremaining == 0)) { 
    $die_str = "";
    foreach my $mkey (@mkey_A) { 
      if(scalar(@{$mkey_okey_HA{$mkey}}) > 0) { 
        $die_str .= "\t$mkey: model info file " . $okey_minfo_HR->{$mkey_okey_HA{$mkey}[0]} . " does not exist or is empty\n";
      }
    }
    ofile_FAIL("ERROR, no model libraries remain to use, these libraries are not installed:\n$die_str", 1, undef);
  }

  foreach my $mkey (@mkey_A) { 
    if(scalar(@{$mkey_okey_HA{$mkey}}) > 0) { 
      push(@{$warning_AR}, sprintf("#\n# WARNING: skipping model library %s because it is not installed:\n#          model info file %s does not exist or is empty\n#          option key%s skipped: %s\n", 
                                   $mkey, $okey_minfo_HR->{$mkey_okey_HA{$mkey}[0]}, 
                                   (scalar(@{$mkey_okey_HA{$mkey}}) > 1) ? "s" : "", join(", ", @{$mkey_okey_HA{$mkey}})));
    }
  }
  if(scalar(@{$warning_AR}) > 0) { 
    push(@{$warning_AR}, "#\n");
  }

  return;
}

#################################################################
# Subroutine:  mkey_from_opts()
# Incept:      EPN, Fri Feb 21 14:10:57 2025
#
# Purpose:    Return the mkey set in an options string, if none
#             is set, return $mkey.
#
# Arguments: 
#  $okey:     options key
#  $opts:     options string
#
# Returns:    the arg for the --mkey option, else $mkey
#
# Dies:       never
#
#################################################################
sub mkey_from_opts {
  my $sub_name = "mkey_from_opts";
  my $nargs_exp = 2;
  if(scalar(@_) != $nargs_exp) { die "ERROR $sub_name entered with wrong number of input args"; }

  my ($mkey, $opts) = (@_);

  if($opts =~ /\s+\-\-mkey\s+(\S+)/) {
    return $1;
  }
  return $mkey;
}

#################################################################
# Subroutine:  mlist_from_opts()
# Incept:      EPN, Wed Mar 26 14:34:39 2025
#
# Purpose:    Return the --mlist option from an options string, if
#             it doesn't exist in the options string, return ""
#
# Arguments: 
#  $opts:     options string
#
# Returns:    mlist option from $opts, or "" if it doesn't exist
#
# Dies:       never
#
#################################################################
sub mlist_from_opts {
  my $sub_name = "mlist_from_opts";
  my $nargs_exp = 1;
  if(scalar(@_) != $nargs_exp) { die "ERROR $sub_name entered with wrong number of input args"; }

  my ($opts) = (@_);

  if($opts =~ /\s+(\-\-mlist\s+\S+)/) {
    return $1;
  }
  return "";
}

#################################################################
# Subroutine:  validate_okey_mkey_values_and_fill_other_okey_HA()
# Incept:      EPN, Fri Feb 21 14:25:32 2025
#
# Purpose:    For any $okey_mkey_HR->{$okey}=$mkey values that do not equal
#             $okey, read the minfo file for $mkey and make sure at
#             least one model exists with a name, group or subgroup
#             that, when lowercased and had specials removed, equals
#             $okey. If not, exit with an error.
#
# Arguments: 
#  $okey_AR:        ref to array of okeys
#  $okey_mdir_HR:   hash with mdir values for each okey
#  $okey_mkey_HR:   hash with mkey used for classifying/annotating
#                   for this okey
#  $okey_installed_HR: hash, value is '1' if model library for this okey
#                   is installed, '0' if not; the minfo file check is
#                   skipped for libraries that are not installed
#  $other_okey_HAR: ref to hash of arrays, key is $okey, value is
#                   array of all $okey2 != $okey for which
#                   $okey_mkey_HR{$okey2} = $okey. For example
#                   if $okey is "flavi", $other_okey_HAR->{"flavi"}
#                   could be ("dengue", "hcv").
#
# Returns:    void
#
# Dies:       see 'Purpose'
#
#################################################################
sub validate_okey_mkey_values_and_fill_other_okey_HA {
  my $sub_name = "validate_okey_mkey_values_and_fill_other_okey_HA";
  my $nargs_exp = 5;
  if(scalar(@_) != $nargs_exp) { die "ERROR $sub_name entered with wrong number of input args"; }

  my ($okey_AR, $okey_mdir_HR, $okey_mkey_HR, $okey_installed_HR, $other_okey_HAR) = (@_);

  my $k; 
  my $die_str = "";
  for($k = 0; $k < scalar(@{$okey_AR}); $k++) {
    my $okey = $okey_AR->[$k];
    my $mkey = $okey_mkey_HR->{$okey};
    if($okey ne $mkey) { 
      if(! defined $other_okey_HAR->{$mkey}) {
        @{$other_okey_HAR->{$mkey}} = ();
      }
      # ensure that they have the same exact model directory
      if($okey_mdir_HR->{$okey} ne $okey_mdir_HR->{$mkey}) {
        $die_str .= "Option keys $okey and $mkey are set up to use the same model library but their model library directories differ:\n$okey: $okey_mdir_HR->{$okey}\n$mkey: $okey_mdir_HR->{$mkey}\n\n"; 
      }
      push(@{$other_okey_HAR->{$mkey}}, $okey);
    }
  }

  my @mdl_info_AH = ();
  my %ftr_info_HAH = ();
  my @reqd_mdl_keys_A = ("name", "length");
  my @reqd_ftr_keys_A = ("type", "coords");
  my $other_okey;
  my %found_match_H = (); # key is $okey2 from @{$other_okey_HAR->{$okey}}, value is 1 if found match to $okey2
  my @matching_other_okey_A = (); # array of matching okeys for this mdl
  for($k = 0; $k < scalar(@{$okey_AR}); $k++) {
    $okey = $okey_AR->[$k];
    if((defined $other_okey_HAR->{$okey}) && ($okey_installed_HR->{$okey})) {
      # we need to find at least one model with name/group/subgroup that matches $other_okey
      # (we can't check this if the library is not installed, but then it will be skipped)
      foreach $other_okey (@{$other_okey_HAR->{$okey}}) {
        $found_match_H{$other_okey} = 0;
      }
      my $minfo_file = $okey_mdir_HR->{$okey} . "/" . $okey . ".minfo";
      @mdl_info_AH = ();
      %ftr_info_HAH = ();
      utl_FileValidateExistsAndNonEmpty($minfo_file, "$okey model info file", undef, 1, undef);
      vdr_ModelInfoFileParse($minfo_file, \@reqd_mdl_keys_A, \@reqd_ftr_keys_A, \@mdl_info_AH, \%ftr_info_HAH, undef);
      my $nmdl = scalar(@mdl_info_AH);
      for(my $m = 0; $m < $nmdl; $m++) {
        # this model may only match to 0 or 1 of the $other_okey_HAR->{$okey} values
        @matching_other_okey_A = ();
        my ($grp, $subgrp, undef, undef) = model_info_group_and_subgroup(\%{$mdl_info_AH[$m]});
        find_matching_okeys(\@{$other_okey_HAR->{$okey}},
                            $mdl_info_AH[$m]{"name"}, $grp, $subgrp,
                            \@matching_other_okey_A);
        if(scalar(@matching_other_okey_A) > 1) {
          my $fail_str = "ERROR, model " . $mdl_info_AH[$m]{"name"} . " matches multiple alternative option keys:\n";
          foreach my $matching_other_okey (@matching_other_okey_A) { $fail_str .= $matching_other_okey . "\n"; }
          ofile_FAIL($fail_str, 1, undef);
        }
        elsif(scalar(@matching_other_okey_A) == 1) {
          $found_match_H{$matching_other_okey_A[0]} = 1;
        }
      } # end of (for(my $m = 0; $m < $nmdl; $m++)
      foreach $other_okey (@{$other_okey_HAR->{$okey}}) {
        if($found_match_H{$other_okey} != 1) {
          $die_str .= "When examining $okey library, found no models with names, groups or subgroups that match $other_okey\n\n"; 
        }
      }
    } # end of if(defined $other_okey_HAR->{$okey}
  } # end of for ($k = 0; $k < scalar(@{$okey_AR}; $k++)    

  if($die_str ne "") {
    die "ERROR: $die_str"; 
  }
  
  return;
}

#################################################################
# Subroutine:  model_info_group_and_subgroup
# Incept:      EPN, Tue Dec 22 2026 (w/Claude)
#
# Purpose:    Return the group and subgroup of a model from its
#             model info hash. A value that starts with :FILE:
#             is not a group or subgroup name, it names the
#             alignment file that group and subgroup are read from
#             for each sequence (nearest-neighbor classification),
#             so return undef for the group/subgroup in that case
#             (as v-annotate.pl does), and return the alignment
#             file name separately.
#
# Arguments: 
#  $mdl_info_HR:  ref to model info hash for one model
#
# Returns:    4 values:
#             $grp:             group name, undef if none or if read from a file
#             $subgrp:          subgroup name, undef if none or if read from a file
#             $grp_aln_file:    file group is read from, undef if none
#             $subgrp_aln_file: file subgroup is read from, undef if none
#
# Dies:       never
#
#################################################################
sub model_info_group_and_subgroup { 
  my $sub_name = "model_info_group_and_subgroup";
  my $nargs_exp = 1;
  if(scalar(@_) != $nargs_exp) { die "ERROR $sub_name entered with wrong number of input args"; }

  my ($mdl_info_HR) = (@_);

  my $grp             = $mdl_info_HR->{"group"};
  my $subgrp          = $mdl_info_HR->{"subgroup"};
  my $grp_aln_file    = (defined $grp)    ? vdr_ModelInfoCheckForFileKey($grp)    : undef;
  my $subgrp_aln_file = (defined $subgrp) ? vdr_ModelInfoCheckForFileKey($subgrp) : undef;
  if(defined $grp_aln_file)    { $grp    = undef; }
  if(defined $subgrp_aln_file) { $subgrp = undef; }

  return ($grp, $subgrp, $grp_aln_file, $subgrp_aln_file);
}

#################################################################
# Subroutine:  find_matching_okeys
# Incept:      EPN, Tue Feb 25 13:33:31 2025
#
# Purpose:    Given a list of possible matching okeys, check if
#             $mdl, $grp, or $subgrp matches any of those okeys
#             and fill the return @{$matching_other_okey_AR} with
#             all matches. We should have zero or 1 match, but
#             we return all matches, caller can decide what to do
#             if there are more than one.
#
# Arguments: 
#  $other_okey_AR:  ref to array of okeys to check
#  $mdl:            model name, will not be undef
#  $grp:            group name, may be undef
#  $subgrp:         subgroup name, may be undef
#  $matching_other_okey_AR: ref to array of matching okeys, filled here
#
# Returns:    void
#
#################################################################
sub find_matching_okeys { 
  my $sub_name = "find_matching_keys";
  my $nargs_exp = 5;
  if(scalar(@_) != $nargs_exp) { die "ERROR $sub_name entered with wrong number of input args"; }

  my ($other_okey_AR, $mdl, $grp, $subgrp, $matching_other_okey_AR) = (@_);

  @{$matching_other_okey_AR} = ();

  # remove special characters from mdl, grp and subgrp and make them all lowercase
  # and do the same for okey values
  # we check for identity after doing this so e.g. 'sarscov2' will match 'SARS-CoV-2'
  $mdl =~ tr/A-Z/a-z/;
  $mdl =~ s/[^a-z0-9]//g;
  if(defined $grp) { 
    $grp =~ tr/A-Z/a-z/;
    $grp =~ s/[^a-z0-9]//g;
  }
  if(defined $subgrp) { 
    $subgrp  =~ tr/A-Z/a-z/;
    $subgrp  =~ s/[^a-z0-9]//g;
  }
  foreach my $other_okey (@{$other_okey_AR}) {
    my $tocompare_other_okey = $other_okey;
    $tocompare_other_okey =~ tr/A-Z/a-z/;
    $tocompare_other_okey =~ s/[^a-z0-9]//g;
    if(($mdl eq $tocompare_other_okey) || 
       ((defined $grp)    && ($grp    eq $tocompare_other_okey)) ||
       ((defined $subgrp) && ($subgrp eq $tocompare_other_okey))) { 
      push(@{$matching_other_okey_AR}, $other_okey);
    }
  }
  
  return;
}

