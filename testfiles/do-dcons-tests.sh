#!/bin/bash

RETVAL=0;

$VADRSCRIPTSDIR/v-test.pl -f --rmout $VADRSCRIPTSDIR/testfiles/dengue.cons.testin vt-dcons
if [ "$?" -eq 0 ]; then
   echo "Success: all tests passed [do-dcons-tests.sh]"
   exit 0
else 
   echo "FAIL: at least one test failed [do-dcons-tests.sh]"
   exit 1
fi
