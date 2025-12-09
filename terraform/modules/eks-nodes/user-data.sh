#!/bin/bash
set -ex

# Install amazon-efs-utils (fixes mount.nfs4 errors)
yum install -y amazon-efs-utils

# Update efs-utils.conf for production
cat >> /etc/amazon/efs/efs-utils.conf <<EOC

[mount]
fips_mode_enabled = ${is_govcloud}
retry_nfs_mount_command = true
stunnel_debug_enabled = false

[mount-watchdog]
enabled = true
poll_interval_sec = 1
unmount_grace_period_sec = 30
EOC

# Ensure NFS client is installed
yum install -y nfs-utils

# Start and enable rpcbind
systemctl enable rpcbind
systemctl start rpcbind
