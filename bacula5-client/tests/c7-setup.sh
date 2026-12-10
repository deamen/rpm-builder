#!/bin/bash
# Test director + storage daemon: stock CentOS 7 bacula 5.2.13 with sqlite catalog
sed -i -e 's|^mirrorlist=|#mirrorlist=|' -e 's|^#baseurl=http://mirror.centos.org/centos/\$releasever|baseurl=https://vault.centos.org/7.9.2009|' /etc/yum.repos.d/CentOS-Base.repo
yum -y -q install bacula-director bacula-storage bacula-console sqlite 2>&1 | tail -3
rpm -q bacula-director bacula-storage bacula-console bacula-libs
alternatives --set libbaccats.so /usr/lib64/libbaccats-sqlite3.so
cd /etc/bacula
sed -i 's/@@[A-Z_]*PASSWORD@@/testpw123/g' *.conf
# sqlite catalog
sed -i 's|dbname = "bacula"; dbuser = "bacula"; dbpassword = ""|dbname = "bacula"; dbuser = "bacula"; dbpassword = ""|' bacula-dir.conf
mkdir -p /var/spool/bacula /tmp/bacula-restores; chown bacula:bacula /var/spool/bacula
su -s /bin/bash bacula -c '/usr/libexec/bacula/create_sqlite3_database && /usr/libexec/bacula/make_sqlite3_tables' 2>&1 | tail -3
bacula-dir -t -u bacula -g bacula -c /etc/bacula/bacula-dir.conf && echo DIR_CONF_OK
bacula-sd -t -c /etc/bacula/bacula-sd.conf && echo SD_CONF_OK
