# name:w:h:spp ... three at a time
cd /tmp/pm; printf '%s\n' "$@" | xargs -P 3 -I{} sh -c 'IFS=:; set -- {}; OMP_NUM_THREADS=2 timeout 500 /tmp/bl/bin/python go.py $1 $2 $3 $4 $5 2>&1 | grep -E "Error|RENDERED|line [0-9]+, in <mod|File .<str"'
