#!/bin/bash
# Fresh RHEL9 userland: install the RPM, configure, create test data, start the FD
dnf -y -q install /rpm/bacula5-client-*.x86_64.rpm acl attr procps-ng iproute 2>&1 | tail -3
rpm -q bacula5-client; rpm -V bacula5-client && echo RPM_VERIFY_OK
ldd /usr/sbin/bacula-fd | grep -E 'not found|ssl|crypto' ; echo "ldd-missing-or-ssl-lines: $(ldd /usr/sbin/bacula-fd | grep -cE 'not found|ssl|crypto')"
sed -i 's/@@FD_PASSWORD@@/testpw123/; s/@@MON_FD_PASSWORD@@/monpw/' /etc/bacula/bacula-fd.conf
grep -vE '^\s*#|^$' /etc/bacula/bacula-fd.conf
bacula-fd -t -c /etc/bacula/bacula-fd.conf && echo FD_CONF_OK
rm -rf /testdata; mkdir -p /testdata/sub/deep
cp -a /usr/share/licenses /testdata/doc; cp -a /usr/bin/g* /testdata/sub/ 2>/dev/null
head -c 50000000 /dev/urandom > /testdata/random.bin
truncate -s 3G /testdata/sparse3g.img; echo tail >> /testdata/sparse3g.img
echo hello > /testdata/a.txt; ln /testdata/a.txt /testdata/a-hardlink.txt; ln -s a.txt /testdata/a-symlink
echo "unicode" > "/testdata/sub/deep/fïlé nämé with spaces.txt"
setfacl -m u:nobody:rwx /testdata/a.txt; setfattr -n user.test -v bacula5 /testdata/a.txt
chown 1234:5678 /testdata/random.bin; touch -d '2001-02-03 04:05:06' /testdata/a-old
getfattr -m - -d /testdata/a.txt 2>/dev/null | grep -v '^#'
v=$(getfattr -n security.selinux --only-values /testdata/a.txt 2>/dev/null | tr -d '\0'); touch /tmp/x; setfattr -n security.selinux -v "$v" /tmp/x; echo "can-set-selinux-xattr rc=$?"
. /etc/sysconfig/bacula-fd; /usr/sbin/bacula-fd -c /etc/bacula/bacula-fd.conf -u $FD_USER -g $FD_GROUP; sleep 1; pgrep -a bacula-fd; ss -ltn | grep 9102
