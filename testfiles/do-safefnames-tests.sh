#!/bin/bash

RETVAL=0;

$VADRSCRIPTSDIR/v-test.pl -f --rmout $VADRSCRIPTSDIR/testfiles/safefnames.testin vt-safefnames
if [ "$?" -eq 0 ]; then
   echo "Success: all tests passed [do-safefnames-tests.sh]"
   exit 0
else 
   echo "FAIL: at least one test failed [do-safefnames-tests.sh]"
   exit 1
fi
