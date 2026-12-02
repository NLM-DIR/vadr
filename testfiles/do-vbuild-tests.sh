#!/bin/bash

RETVAL=0;

$VADRSCRIPTSDIR/v-test.pl -f --rmout $VADRSCRIPTSDIR/testfiles/vbuild.testin vt-vbuild
if [ "$?" -eq 0 ]; then
   echo "Success: all tests passed [do-vbuild-tests.sh]"
   exit 0
else 
   echo "FAIL: at least one test failed [do-vbuild-tests.sh]"
   exit 1
fi
