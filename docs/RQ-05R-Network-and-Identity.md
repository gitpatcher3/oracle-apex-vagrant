# RQ-05R.1–3 — Network and guest identity

Status: R.1 and R.2 qualified; R.3 deferred. Historical test plan follows. Baseline: 4807fd7.

- R.1: required network.sshPort, integer 1024–65535, distinct from enabled application ports. Fixed loopback forward to guest 22; no automatic correction. Existing reference VMs retain their original revisions/configuration.
- R.2: derive hostname from organisationCode-vmName, lowercase and replace underscores with hyphens; reject invalid or overlong DNS labels. Choose unique normalised identities. OS preparation sets the hostname before Oracle installation, refuses a rename if database RPM/state/oratab indicates an existing installation, and maintains a tagged /etc/hosts entry using the guest's default-route IPv4 source address. The supported topology is the existing single NAT interface. OS smoke checks hostname and resolution; host smoke checks configured SSH port. No additional smoke count.
- R.3: VirtualBox supports sharedfolder add --readonly, but Vagrant's documented VirtualBox synced-folder options do not expose this flag. Do not add unqualified provider hooks or manually change Vagrant-owned mappings. Retain guest ro and disabled symlink creation. Provider-level protection deferred unless a reliable supported integration is found. See https://docs.hashicorp.com/vagrant/docs/synced-folders/virtualbox and https://docs.oracle.com/en/virtualization/virtualbox/7.0/user/vboxmanage.html.

## Targeted acceptance

Before R.4: validate configuration and reject missing/invalid/duplicate SSH ports and invalid derived hostname. No VM creation required.

After R.4: clean DEMO-LAB-RVM installation with SSH 2225, database 1525, HTTPS 8447, hostname demo-lab-rvm. Verify ssh-config and actual loopback forwarding; hostname and getent resolution to NAT address; database connectivity; guest read-only media. Test saved-state resume with another VM on a different SSH port and verify no reassignment. Test occupied port rejection using a disposable test project or temporary host listener, not by changing existing VM mappings. Run consolidated Test-VM and agreed repeat/lifecycle tests. Do not repeat unaffected component qualification.

Static checks: Ruby and Bash syntax passed; Ruby configuration loader accepted example and rejected missing, out-of-range, non-integer and duplicate SSH ports. Subsequent Windows runtime validation, duplicate configured port rejection, hostname resolution and fixed-port coexistence passed. External occupied-port failure injection was not performed.
