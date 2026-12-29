# Lab 12: stop in average() on the target and show the wrong loop.
# verify.sh passes the "target remote" command before this file.
set pagination off
set confirm off
break average
continue
backtrace
info args
next
print samples[0]@count
finish
kill
quit
