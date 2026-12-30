#!/bin/bash
# plesk_import_mail.sh v2.1
#
# Usage: plesk_import_mail.sh <domain> <mailname> <mailname_src_dir>
# Example: plesk_import_mail.sh websavers.ca jordan /home/websavers/mailaccounts/jordan
# Check to make sure the mailname_src_dir provided contains the inbox mails and mail folders!
#

die () {
    echo >&2 "$@"
    exit 1
}

[ "$#" -eq 3 ] || die "3 arguments required, $# provided"

DOMAIN=$1
MAILNAME=$2
SRC_DIR=$3

# Reject path traversal / separators in the destination components so the
# import (and the recursive chown below) can only target the intended
# mailbox, even if the arguments come from untrusted migration data.
case "$DOMAIN" in
  ''|*/*|*..*|*[[:space:]]*) die "invalid domain: $DOMAIN" ;;
esac
case "$MAILNAME" in
  ''|*/*|*..*|*[[:space:]]*) die "invalid mailname: $MAILNAME" ;;
esac

DST_DIR=/var/qmail/mailnames/$DOMAIN/$MAILNAME/Maildir

if [ -d "$DST_DIR" ] && [ -d "$SRC_DIR" ]; then
  # Refuse hardlinks: --safe-links only covers symlinks, so a customer
  # backup containing a hardlink to a file outside the source tree would
  # otherwise have that file's contents copied into the Maildir and then
  # chowned to popuser below. Maildir messages are never hardlinked to
  # files outside the mailbox in a legitimate backup.
  if [ -n "$(find "$SRC_DIR" -type f -links +1 -print -quit)" ]; then
    die "source contains hardlinked files; refusing to import"
  fi
  # --no-devices/--no-specials: -a as root would otherwise recreate
  # device nodes and special files (FIFOs) inside the Maildir.
  # --chmod: do not preserve world-readable permissions from the backup;
  # imported mail should be owner-only like a normal Maildir.
  rsync -avt --progress --safe-links --no-devices --no-specials \
    --chmod=Du=rwx,Fu=rw,go= \
    "$SRC_DIR/" "$DST_DIR/" --exclude ".Trash" --exclude "courierimap*" --exclude "dovecot*"
  chown -R popuser:popuser "$DST_DIR"
else
  echo "Error: directory does not exist. Src: $SRC_DIR | Dest: $DST_DIR"
fi
