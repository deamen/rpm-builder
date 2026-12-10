#!/bin/bash
# Add test jobs to the el7 director, start dir+sd, run backups and a restore
cd /etc/bacula
if ! grep -q T-gzip bacula-dir.conf; then cat >> bacula-dir.conf <<'CONF'
FileSet { Name = "T-gzip"
  Include { Options { signature = MD5; compression = GZIP; aclsupport = yes; xattrsupport = yes; sparse = yes }
    File = /testdata } }
FileSet { Name = "T-lzo-sha1"
  Include { Options { signature = SHA1; compression = LZO; aclsupport = yes; xattrsupport = yes; sparse = yes }
    File = /testdata } }
FileSet { Name = "T-plain"
  Include { Options { signature = MD5 }
    File = /testdata/doc
    File = /testdata/a.txt } }
Job { Name = "T-gzip"; JobDefs = "DefaultJob"; FileSet = "T-gzip" }
Job { Name = "T-lzo-sha1"; JobDefs = "DefaultJob"; FileSet = "T-lzo-sha1" }
Job { Name = "T-plain"; JobDefs = "DefaultJob"; FileSet = "T-plain"; Accurate = yes }
CONF
fi
bacula-dir -t -u bacula -g bacula -c bacula-dir.conf || exit 1
pkill bacula-dir; pkill bacula-sd; sleep 1
bacula-sd -c /etc/bacula/bacula-sd.conf; bacula-dir -u bacula -g bacula -c /etc/bacula/bacula-dir.conf; sleep 2
bconsole <<'BC'
status client=bacula-fd
label storage=File volume=TestVol001 pool=Default
run job=T-gzip level=Full yes
run job=T-lzo-sha1 level=Full yes
run job=T-plain level=Full yes
wait
messages
list jobs
BC
