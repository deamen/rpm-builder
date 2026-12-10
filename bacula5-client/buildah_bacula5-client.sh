#!/bin/bash

set -e

# Define the container name
export container=$(buildah from quay.io/deamen/rpm-builder-ubi)

# Define the spec file name
spec_file="bacula5-client.spec"

# The sources and patches come from the CentOS 7 source package
srpm="bacula-5.2.13-23.1.el7.src.rpm"
srpm_url="https://vault.centos.org/7.9.2009/os/Source/SPackages/$srpm"
srpm_sha256="6103f69533c5f5ab86bcb74530aaf5e88fb0c77723c95d3c1bd57d0934f534b0"

# Install the build dependencies
buildah run $container -- microdnf install -y gcc gcc-c++ make patch perl sed diffutils findutils \
    libacl-devel libcap-devel lzo-devel zlib-devel systemd-rpm-macros

# Download the el7 SRPM, check it and unpack it into /root/rpmbuild/SOURCES
buildah run $container -- curl -sSfL -o /root/$srpm $srpm_url
buildah run $container -- sh -c "echo '$srpm_sha256  /root/$srpm' | sha256sum -c -"
buildah run $container -- rpm -i /root/$srpm

# Copy the spec file into the container
buildah copy $container bacula5-client/$spec_file /root/rpmbuild/SPECS/

# Build the RPM
buildah run $container -- rpmbuild -ba /root/rpmbuild/SPECS/$spec_file


copy_script="copy_artifacts.sh"
cat << 'EOS' > $copy_script
#!/bin/sh
mnt=$(buildah mount $container)
cp $mnt/root/rpmbuild/RPMS/x86_64/bacula5-client-*.rpm $mnt/root/rpmbuild/SRPMS/bacula5-client-*.src.rpm ./out/
buildah umount $container
EOS
chmod a+x $copy_script
buildah unshare ./$copy_script
rm ./$copy_script
buildah rm $container


echo "RPM build complete and copied to ./out/."
