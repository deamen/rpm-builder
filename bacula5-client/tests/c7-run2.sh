#!/bin/bash
# Control: stock el7 bacula-client 5.2.13 in the same kind of container, on port 9112
yum -y -q install bacula-client attr acl 2>&1 | tail -1; rpm -q bacula-client
cd /etc/bacula
sed -i 's/@@[A-Z_]*PASSWORD@@/testpw123/g; s/FDport = 9102/FDport = 9112/' bacula-fd.conf
mkdir -p /testdata-c7; cp -a /usr/share/doc/bacula-* /testdata-c7/ 2>/dev/null; echo hello > /testdata-c7/a.txt; setfattr -n user.test -v bacula5 /testdata-c7/a.txt; setfacl -m u:nobody:rwx /testdata-c7/a.txt
if ! grep -q c7-fd bacula-dir.conf; then cat >> bacula-dir.conf <<'CONF'
Client { Name = c7-fd; Address = localhost; FDPort = 9112; Catalog = MyCatalog; Password = "testpw123" }
FileSet { Name = "T-c7"
  Include { Options { signature = MD5; compression = GZIP; aclsupport = yes; xattrsupport = yes }
    File = /testdata-c7 } }
Job { Name = "T-c7"; JobDefs = "DefaultJob"; Client = c7-fd; FileSet = "T-c7" }
Job { Name = "T-verify"; JobDefs = "DefaultJob"; FileSet = "T-gzip"; Type = Verify; Level = VolumeToCatalog }
CONF
fi
sed -i 's/^FileDaemon {.*/&\n/' bacula-fd.conf
sed -i 's/Name = bacula-fd/Name = c7-fd/' bacula-fd.conf
bacula-dir -t -u bacula -g bacula -c bacula-dir.conf || exit 1
pkill bacula-dir; pkill bacula-sd; pkill bacula-fd; sleep 2; rm -f /var/run/bacula-*.pid
bacula-fd -c /etc/bacula/bacula-fd.conf; bacula-sd -c /etc/bacula/bacula-sd.conf; bacula-dir -u bacula -g bacula -c /etc/bacula/bacula-dir.conf; sleep 2
bconsole <<'BC'
status client=bacula-fd
run job=T-gzip level=Full yes
run job=T-lzo-sha1 level=Full yes
run job=T-c7 level=Full yes
wait
messages
list jobs
BC
