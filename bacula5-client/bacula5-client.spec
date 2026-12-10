# Client-only rebuild of the CentOS 7 bacula 5.2.13-23.1.el7 file daemon for RHEL 9.
#
# Why this exists: the RHEL 9 AppStream bacula-client is 11.x, and a Bacula file
# daemon must not be newer than its Director / Storage daemon. This is a stopgap
# for sites whose Director is still 5.2.x on CentOS 7.
#
# Sources and patches come from the el7 SRPM; buildah_bacula5-client.sh fetches it.
#
# Differences from the el7 bacula-client package:
#  * Built WITHOUT OpenSSL: 5.2.13 uses pre-1.1 OpenSSL APIs and does not compile
#    against OpenSSL 3. So no TLS and no PKI data encryption/signing in this build.
#  * bacula-non-free-code.patch (Patch9 in the el7 spec) is NOT applied. That patch
#    deletes the bundled RFC 3174 SHA1 and relies on OpenSSL for it; without
#    OpenSSL the bundled copy is needed. Red Hat removed that code for licence
#    reasons, so do not redistribute the built RPM.
#  * No tcp_wrappers (gone from RHEL 9), no python plugin, no bat/console.
#  * -fno-lifetime-dse: Bacula's SMARTALLOC operator new zeroes the object and the
#    constructors rely on it; GCC >= 6 may otherwise drop that memset.
#  * Creates the bacula user/group itself (el7 did that in bacula-common).
#  * One self-contained package (el7 split this over bacula-client, -common, -libs)
#    under a different name, so `dnf update` does not replace it with 11.x.

%global _lto_cflags %{nil}
%global debug_package %{nil}
%global _hardened_build 1

Name:           bacula5-client
Version:        5.2.13
Release:        23.1.1%{?dist}
Summary:        Bacula 5.2.13 file daemon (el7 rebuild for RHEL 9, no TLS)
License:        AGPLv3 with exceptions
URL:            http://www.bacula.org
Source0:        bacula-%{version}.tar.gz
Source10:       bacula-fd.service
Source15:       bacula-fd.sysconfig
Patch1:         bacula-5.0.2-openssl.patch
Patch5:         bacula-5.2.12-seg-fault.patch
Patch7:         bacula-help-update.patch
Patch8:         bacula-aarch64.patch
Patch10:        bacula-multilib.patch
Patch11:        bacula-name-length.patch

BuildRequires:  gcc gcc-c++ make perl sed
BuildRequires:  libacl-devel libcap-devel lzo-devel zlib-devel
BuildRequires:  systemd-rpm-macros
%{?systemd_requires}
Requires(pre):  shadow-utils

# Same files as the AppStream client
Conflicts:      bacula-client

%description
Bacula 5.2.13 file daemon (backup client) rebuilt from the CentOS 7 source
package bacula-5.2.13-23.1.el7 for RHEL 9, for use with a 5.2.x Director and
Storage daemon. Built without OpenSSL: TLS and PKI encryption are not available.

%prep
%setup -q -n bacula-%{version}
%patch -P1 -p2 -b .openssl
%patch -P5 -p1 -b .seg-fault
%patch -P7 -p1 -b .help-update
%patch -P8 -p1 -b .aarch64
%patch -P10 -p1 -b .multilib
%patch -P11 -p1 -b .name-length

%build
OPT="-O2 -g -fstack-protector-strong -D_FORTIFY_SOURCE=2 -fno-lifetime-dse -fno-delete-null-pointer-checks -fwrapv"
export CFLAGS="$OPT -fPIE -Wl,-z,relro,-z,now"
export CXXFLAGS="$OPT -fPIE"
export CPPFLAGS="$OPT"
export LDFLAGS="-pie -Wl,-z,relro,-z,now"
./configure \
        --prefix=%{_prefix} --sbindir=%{_sbindir} --libdir=%{_libdir} --mandir=%{_mandir} \
        --sysconfdir=%{_sysconfdir}/bacula \
        --with-hostname=localhost \
        --with-basename=bacula \
        --with-dir-password=@@DIR_PASSWORD@@ \
        --with-fd-password=@@FD_PASSWORD@@ \
        --with-mon-fd-password=@@MON_FD_PASSWORD@@ \
        --with-working-dir=%{_localstatedir}/spool/bacula \
        --with-bsrdir=%{_localstatedir}/spool/bacula \
        --with-logdir=%{_localstatedir}/log/bacula \
        --with-scriptdir=%{_libexecdir}/bacula \
        --with-plugindir=%{_libdir}/bacula \
        --with-subsys-dir=%{_localstatedir}/lock/subsys \
        --with-pid-dir=%{_localstatedir}/run \
        --enable-client-only \
        --disable-conio --disable-readline --disable-bat \
        --enable-largefile --enable-smartalloc \
        --disable-rpath \
        --without-openssl --without-tcp-wrappers --without-python --without-x

# Remove RPATH
sed -i 's|^hardcode_libdir_flag_spec=.*|hardcode_libdir_flag_spec=""|g' libtool
sed -i 's|^runpath_var=LD_RUN_PATH|runpath_var=DIE_RPATH_DIE|g' libtool

make %{?_smp_mflags}

%install
make install DESTDIR=%{buildroot}

# Keep only the file daemon, its versioned libraries and the bpipe plugin
rm -f  %{buildroot}%{_libdir}/*.la
find %{buildroot}%{_libdir} -maxdepth 1 -type l -name "libbac*.so" -delete
rm -rf %{buildroot}%{_libexecdir}/bacula %{buildroot}%{_datadir}/doc
rm -f  %{buildroot}%{_sbindir}/{bacula,bconsole,btraceback}
rm -f  %{buildroot}%{_sysconfdir}/bacula/bconsole.conf
rm -rf %{buildroot}%{_mandir}/man1
find %{buildroot}%{_mandir}/man8 -type f ! -name 'bacula-fd.8*' -delete
chmod 755 %{buildroot}%{_sbindir}/bacula-fd %{buildroot}%{_libdir}/libbac*.so %{buildroot}%{_libdir}/bacula/*.so

install -m 644 -D %{SOURCE10} %{buildroot}%{_unitdir}/bacula-fd.service
install -m 644 -D %{SOURCE15} %{buildroot}%{_sysconfdir}/sysconfig/bacula-fd
install -d -m 750 %{buildroot}%{_localstatedir}/spool/bacula
install -d -m 750 %{buildroot}%{_localstatedir}/log/bacula

%pre
# Same user/group (133) the el7 bacula-common package created
getent group bacula >/dev/null || groupadd -g 133 -r bacula
getent passwd bacula >/dev/null || useradd -u 133 -r -s /sbin/nologin -d %{_localstatedir}/spool/bacula -M -c 'Bacula Backup System' -g bacula bacula
exit 0

%post
/sbin/ldconfig
%systemd_post bacula-fd.service

%preun
%systemd_preun bacula-fd.service

%postun
/sbin/ldconfig
%systemd_postun_with_restart bacula-fd.service

%files
%license LICENSE
%doc ChangeLog ReleaseNotes
%{_sbindir}/bacula-fd
%{_libdir}/libbac-%{version}.so
%{_libdir}/libbaccfg-%{version}.so
%{_libdir}/libbacfind-%{version}.so
%{_libdir}/libbacpy-%{version}.so
%dir %{_libdir}/bacula
%{_libdir}/bacula/bpipe-fd.so
%{_unitdir}/bacula-fd.service
%dir %attr(755,root,root) %{_sysconfdir}/bacula
%attr(640,root,root) %config(noreplace) %{_sysconfdir}/bacula/bacula-fd.conf
%config(noreplace) %{_sysconfdir}/sysconfig/bacula-fd
%{_mandir}/man8/bacula-fd.8*
%dir %attr(750,bacula,bacula) %{_localstatedir}/spool/bacula
%dir %attr(750,bacula,bacula) %{_localstatedir}/log/bacula

%changelog
* Wed Dec 09 2026 Song Tang <deamen@gmail.com> - 5.2.13-23.1.1
- Client-only rebuild of bacula-5.2.13-23.1.el7 for RHEL 9 (no OpenSSL/TLS)
