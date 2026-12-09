#!/bin/bash

RETVAL=0;

$VADRSCRIPTSDIR/v-test.pl -f --rmout $VADRSCRIPTSDIR/testfiles/nnclass.testin vt-nnclass
if [ "$?" -ne 0 ]; then
   RETVAL=1;
fi

# a classification alignment that group (subgroup) is read from must have
# #=GS GP (SG) annotation for every sequence, v-annotate.pl should exit
# with an error at startup if not
for v in nosg:SG nogp:GP; do
   m=${v%%:*}; tag=${v##*:}
   perl $VADRSCRIPTSDIR/v-annotate.pl -f --mdir $VADRSCRIPTSDIR/testfiles/models -m $VADRSCRIPTSDIR/testfiles/models/toy-nn.cm -i $VADRSCRIPTSDIR/testfiles/models/toy-nn-$m.minfo $VADRSCRIPTSDIR/testfiles/toy-nn-nnclass.fa va-toy-nn-$m > va-toy-nn-$m.out 2>&1
   if [ "$?" -eq 0 ]; then
      echo "FAIL: toy-nn-$m.minfo did not cause an error"
      RETVAL=1;
   elif ! grep -q "but 1 of 3 sequences in it have no #=GS $tag annotation" va-toy-nn-$m.out; then
      echo "FAIL: toy-nn-$m.minfo did not cause the expected error"
      RETVAL=1;
   else
      echo "Success: toy-nn-$m.minfo caused the expected error"
   fi
   rm -rf va-toy-nn-$m va-toy-nn-$m.out
done

# the same alignment is fine with --ignore_nnclass (it is not read), and an
# alignment without any SG annotation is fine if only group is read from it
for v in "nosg:--ignore_nnclass" "grponly:"; do
   m=${v%%:*}; opt=${v#*:}
   perl $VADRSCRIPTSDIR/v-annotate.pl -f $opt --mdir $VADRSCRIPTSDIR/testfiles/models -m $VADRSCRIPTSDIR/testfiles/models/toy-nn.cm -i $VADRSCRIPTSDIR/testfiles/models/toy-nn-$m.minfo $VADRSCRIPTSDIR/testfiles/toy-nn-nnclass.fa va-toy-nn-$m > va-toy-nn-$m.out 2>&1
   if [ "$?" -ne 0 ]; then
      echo "FAIL: toy-nn-$m.minfo $opt caused an error"
      RETVAL=1;
   elif [ "$m" = "grponly" ] && ! grep -q "seq1_should_be_E30 .* EVB  *- " va-toy-nn-$m/va-toy-nn-$m.vadr.sqc; then
      echo "FAIL: toy-nn-$m.minfo did not give group EVB and no subgroup"
      RETVAL=1;
   else
      echo "Success: toy-nn-$m.minfo $opt ran without error"
   fi
   rm -rf va-toy-nn-$m va-toy-nn-$m.out
done

if [ "$RETVAL" -eq 0 ]; then
   echo "Success: all tests passed [do-nnclass-tests.sh]"
   exit 0
else
   echo "FAIL: at least one test failed [do-nnclass-tests.sh]"
   exit 1
fi
