#!/bin/bash

RETVAL=0;

# toy-cc.consensus: miniscripts/vadr-check-model-consensus.pl
$VADRSCRIPTSDIR/v-test.pl -f --rmout $VADRSCRIPTSDIR/testfiles/toy-cc.consensus.testin toy-cc.consensus
if [ "$?" -ne 0 ]; then
   RETVAL=1;
fi   

if [ "$RETVAL" -eq 0 ]; then
   echo "Success: all tests passed [do-consensus-tests.sh]"
   exit 0
else 
   echo "FAIL: at least one test failed [do-consensus-tests.sh]"
   exit 1
fi
