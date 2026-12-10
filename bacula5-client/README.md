# bacula5-client

Bacula 5.2.13 file daemon for RHEL 9, rebuilt from the CentOS 7 source package
`bacula-5.2.13-23.1.el7`. RHEL 9 AppStream ships bacula-client 11.x, and a file
daemon must not be newer than its Director, so this is a stopgap for a Director
that is still 5.2.x.

## Build

Run from the repo root:

```
./bacula5-client/buildah_bacula5-client.sh
```

The script downloads the el7 SRPM from vault.centos.org, checks its sha256 and
writes the RPM and SRPM to `out/`.

## Differences from the el7 client

- No OpenSSL, so no TLS and no PKI encryption: 5.2.13 does not compile against OpenSSL 3
- `bacula-non-free-code.patch` is not applied, because the bundled SHA1 is needed without OpenSSL
  - Red Hat removed that code for licence reasons: do not redistribute the built RPM
- No tcp_wrappers, python plugin or console
- Built with `-fno-lifetime-dse`, because Bacula's allocator zeroes objects and the constructors rely on it
- One package named `bacula5-client`, so `dnf update` does not replace it with 11.x
  - It conflicts with `bacula-client` and creates the `bacula` user (uid 133) itself

## Tests

The scripts in `tests/` were run by hand in containers sharing one network namespace:

- `c7-setup.sh`: stock el7 Director and Storage daemon 5.2.13 with an sqlite catalog, in a CentOS 7 container
- `rpmtest.sh`: installs the RPM (mounted at `/rpm`) in a UBI 9 container, creates test data and starts the file daemon
- `c7-run.sh`: adds test jobs to the Director and runs the backups
- `c7-run2.sh`: control run with the stock el7 client on port 9112, plus a Verify job
