#!/bin/sh
#
# Tests that model names and output directory names that the shell
# would interpret are refused at startup with a clear error, instead
# of being pasted into shell commands (e.g. a model named 'X|true'
# used to make v-annotate.pl run 'true' as a command).
#
# entoy100a.unsafename.minfo is entoy100a.minfo with the model renamed
# from ENTOY100A to 'ENTOY100A|true'; entoy100a-parantheses.minfo
# renames it to 'ENTOY100A(foo)' and entoy100a.plusname.minfo to
# 'ENTOY100A+1'. Only the .minfo is renamed: the
# name is refused when the .minfo is parsed, before the CM is used.
#
RETVAL=0
T=$VADRSCRIPTSDIR/testfiles
M=$T/models
FA=$T/entoy100a-af1.fa
OUT=vt-unsafenames.$$
rm -rf $OUT; mkdir $OUT

# check_fail <test name> <expected error string> <command...>:
# the command must exit non-zero and print the expected error string
check_fail () {
  name=$1; exp=$2; shift 2
  "$@" > $OUT/$name.out 2>&1
  if [ "$?" -eq 0 ]; then
    echo "FAIL: $name: command succeeded but should have failed [do-unsafenames-tests.sh]"
    RETVAL=1
  elif ! grep -q -F -- "$exp" $OUT/$name.out; then
    echo "FAIL: $name: command failed, but not with the expected error message [do-unsafenames-tests.sh]"
    RETVAL=1
  fi
}

# model name containing '|' in the model info file
check_fail va-mdlpipe "has model named ENTOY100A|true which contains character(s) not allowed in model names: '|'" \
  $VADRSCRIPTSDIR/v-annotate.pl -f --pv_skip -m $M/entoy100a.cm -i $M/entoy100a.unsafename.minfo $FA $OUT/va-mdlpipe

# model name containing parentheses (refused before this check existed, too)
check_fail va-mdlparen "has model named ENTOY100A(foo) which contains character(s) not allowed in model names: '(' ')'" \
  $VADRSCRIPTSDIR/v-annotate.pl -f --pv_skip -m $M/entoy100a.cm -i $M/entoy100a-parantheses.minfo $FA $OUT/va-mdlparen

# output directory names containing a space or ';', for each script;
# no directory may be created for any part of the name
check_fail va-dirspace "output directory name $OUT/va $OUT.sp contains character(s) that are not allowed: ' ' (space)" \
  $VADRSCRIPTSDIR/v-annotate.pl -f --pv_skip -m $M/entoy100a.cm -i $M/entoy100a.minfo $FA "$OUT/va $OUT.sp"
check_fail va-dirsemi "output directory name $OUT/va;$OUT.sc contains character(s) that are not allowed: ';'" \
  $VADRSCRIPTSDIR/v-annotate.pl -f --pv_skip -m $M/entoy100a.cm -i $M/entoy100a.minfo $FA "$OUT/va;$OUT.sc"
check_fail vs-dirspace "output directory name $OUT/vs $OUT.sp contains character(s) that are not allowed: ' ' (space)" \
  $VADRSCRIPTSDIR/v-scan.pl -f $FA "$OUT/vs $OUT.sp"
check_fail vb-dirspace "output directory name $OUT/vb $OUT.sp contains character(s) that are not allowed: ' ' (space)" \
  $VADRSCRIPTSDIR/v-build.pl -f NC_039477 "$OUT/vb $OUT.sp"
for d in $OUT/va $OUT/vs $OUT/vb $OUT.sp $OUT.sc; do
  if [ -e "$d" ]; then
    echo "FAIL: a directory named $d was created [do-unsafenames-tests.sh]"
    RETVAL=1
  fi
done

# v-build.pl accession containing '|' (refused before anything is fetched)
check_fail vb-mdlpipe "accession NC_039477|true contains character(s) not allowed in model names: '|'" \
  $VADRSCRIPTSDIR/v-build.pl -f "NC_039477|true" $OUT/vb-mdlpipe

# characters the shell does not treat specially but that are not in
# the allowed set either: refused in a .minfo model name, in a
# v-build.pl accession and in an output directory name
check_fail va-mdlplus "has model named ENTOY100A+1 which contains character(s) not allowed in model names: '+'" \
  $VADRSCRIPTSDIR/v-annotate.pl -f --pv_skip -m $M/entoy100a.cm -i $M/entoy100a.plusname.minfo $FA $OUT/va-mdlplus
i=0
for c in + , : = @; do
  i=`expr $i + 1`
  check_fail vb-mdlpunct$i "accession NC_039477${c}1 contains character(s) not allowed in model names: '$c'" \
    $VADRSCRIPTSDIR/v-build.pl -f "NC_039477${c}1" $OUT/vb-mdlpunct$i
  check_fail va-dirpunct$i "output directory name $OUT/va-dir${c}x contains character(s) that are not allowed: '$c'" \
    $VADRSCRIPTSDIR/v-annotate.pl -f --pv_skip -m $M/entoy100a.cm -i $M/entoy100a.minfo $FA "$OUT/va-dir${c}x"
  if [ -e "$OUT/va-dir${c}x" ]; then
    echo "FAIL: a directory named $OUT/va-dir${c}x was created [do-unsafenames-tests.sh]"
    RETVAL=1
  fi
done

# positive control: a nested output directory name using every allowed
# punctuation character still works
$VADRSCRIPTSDIR/v-annotate.pl -f --pv_skip -m $M/entoy100a.cm -i $M/entoy100a.minfo $FA "$OUT/va-ok._-x" > $OUT/va-ok.out 2>&1
if [ "$?" -ne 0 ]; then
  echo "FAIL: va-ok: v-annotate.pl failed with an allowed output directory name [do-unsafenames-tests.sh]"
  RETVAL=1
fi

if [ "$RETVAL" -eq 0 ]; then
   rm -rf $OUT
   echo "Success: all tests passed [do-unsafenames-tests.sh]"
   exit 0
else
   echo "FAIL: at least one test failed [do-unsafenames-tests.sh]"
   exit 1
fi
