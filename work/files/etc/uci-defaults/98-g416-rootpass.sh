#!/bin/sh
# Public v1.0 default root password: g416admin (change with `passwd`).
# Only fills an empty root password hash; never overwrites an existing one.
HASH='$6$P44J1J7qGvTHqNpb$XxMsUtRwE.avvL96faLr6BLhOH9hpfRIiiisrPvpy0ujUHgUYEvUiKAbi.7W4/2FC4q8gs6Dyn61QLmZV0use1'
if [ -f /etc/shadow ] && grep -q '^root::' /etc/shadow; then
	awk -F: -v OFS=: -v h="$HASH" '$1=="root"{$2=h}1' /etc/shadow > /etc/shadow.new && mv /etc/shadow.new /etc/shadow
	chmod 600 /etc/shadow
fi
exit 0
