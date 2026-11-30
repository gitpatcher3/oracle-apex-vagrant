# Oracle APEX Vagrant

Reproducible Oracle Database and Oracle APEX development virtual machines using Vagrant and VirtualBox.

Developed by [GitPatcher](https://gitpatcher.com) as an independent project supporting Oracle development and deployment workflows, including GitPatcher3 (GP3).

## Project status

Under development. The platform has been installed and qualified manually; automated provisioning is not yet implemented or qualified. There is no supported automated installation procedure or public release at present.

## Initial target platform

| Component | Qualified manual baseline |
| --- | --- |
| Host | Windows, Vagrant and VirtualBox |
| Guest | Oracle Linux 10.1, x86-64 |
| Vagrant base box | `oraclelinux/10`, version `10.1.708` |
| Oracle AI Database Free | 26ai (23.26.4.0.0) |
| Oracle APEX | 26.2.0 |
| Oracle REST Data Services | 26.3.1 |
| Oracle SQLcl | 26.3.1 |
| Java | OpenJDK 21 LTS |

These versions record the manual qualification baseline, not a guarantee of automated installation support. A versioned software manifest will define the exact supported installation assets.

## Design objectives

- Repeatable, unattended installation with explicit failure detection and readiness checks.
- Versioned software dependencies and checksum verification.
- Configurable VM names, resources and host ports.
- HTTPS access with persistent, VM-specific certificates.
- Automatic database and ORDS startup and orderly shutdown.
- Safe reprovisioning without unintended loss of existing data.
- Standalone use and future integration with the GP3 VM Setup Assistant.

The initial scope is local development and tutorial environments, not production deployments. Multiple VM lifecycle management, cloning and application baselining are future extensions.

## Third-party software

Installation media must be obtained from the respective software providers under their applicable terms. This repository does not distribute Oracle installation binaries, support patches, generated VM images or private credentials.

This project is independently developed by GitPatcher and is not an official Oracle product or endorsed by Oracle. Third-party products and trademarks belong to their respective owners.

## Licence

Original project source and documentation are licensed under the [MIT License](LICENSE). Third-party software remains subject to its own licence terms. This licence does not apply to the proprietary GitPatcher3 application.
