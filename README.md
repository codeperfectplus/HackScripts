# HackScripts?

## What is HackScripts?

HackScripts is a collection of scripts that I use to automate the setup of my servers and development environments. Most scripts are written in bash, with a few tools in Python. The installers detect the distribution themselves and work on Debian, Ubuntu and their derivatives as well as Fedora, RHEL, CentOS Stream, Rocky and AlmaLinux.

## How to use HackScripts?

To use HackScripts, clone the whole repository and run the scripts that you need; most of them load shared helpers from `lib/common.sh`, so a single copied file will not work. Run them with `bash`, for example `sudo bash setup/setup_docker.sh`. The scripts are organized into folders based on their purpose. The `setup` folder contains scripts that set up the development environment, the `server` folder contains scripts that set up and check servers, the `database` folder contains database installers and backups, the `other` folder contains general tools, and the `security` folder contains scripts that set up and check security features.


## Scripts List

| Script | Description | Status | Published By | Published On |
| --- | --- | --- | --- | --- |
| [cythonize_project.sh](other/cythonize_project.sh) | Script for cythonizing a project | tested | Deepak Raj | 2026-01-16 |
| [system_doctor.py](server/system_doctor.py) | System Doctor Pro - Storage Intelligence Analysis Tool | not tested | Deepak Raj | 2026-01-16 |
| [generate_pem.sh](setup/generate_pem.sh) | Script to generate PEM keys for an OpenSSH server and authorize them | tested | Deepak Raj | 2025-08-27 |
| [pypi_package_info.py](other/pypi_package_info.py) | Script to show the latest version and release date of PyPI packages | tested | Deepak Raj | 2025-06-01 |
| [setup_docker_centos.sh](setup/setup_docker_centos.sh) | Script to install Docker and Docker Compose on CentOS Stream, RHEL or Fedora | not tested | Deepak Raj | 2024-09-25 |
| [notification.sh](other/notification.sh) | Script to send a desktop notification repeatedly | tested | Deepak Raj | 2024-08-30 |
| [setup_gh_ssh.sh](setup/setup_gh_ssh.sh) | Script to setup SSH keys for multiple GitHub accounts | tested | Deepak Raj | 2024-08-29 |
| [basic_setup.sh](setup/basic_setup.sh) | Script for basic server setup on a Debian/Ubuntu system | tested | Deepak Raj | 2024-08-28 |
| [create_conda_env.sh](setup/create_conda_env.sh) | Script to create a new Conda environment with the latest Python version | not tested | Deepak Raj | 2024-08-28 |
| [install_fail2ban.sh](security/install_fail2ban.sh) | Script to install and configure fail2ban on Ubuntu | tested | Deepak Raj | 2024-08-28 |
| [install_miniconda.sh](setup/install_miniconda.sh) | Script to set up Miniconda on a Linux system | not tested | Deepak Raj | 2024-08-28 |
| [setup_docker.sh](setup/setup_docker.sh) | Script to install Docker and Docker Compose on a Debian/Ubuntu system | tested | Deepak Raj | 2024-08-28 |
| [setup_postgres.sh](database/setup_postgres.sh) | Script to setup PostgreSQL and pgAdmin on a Debian/Ubuntu system | tested | Deepak Raj | 2024-08-28 |
| [setup_redis_server.sh](database/setup_redis_server.sh) | Script to setup Redis server on a Debian/Ubuntu system | tested | Deepak Raj | 2024-08-28 |
| [setup_ssh.sh](setup/setup_ssh.sh) | Script to setup OpenSSH server and firewall on Ubuntu | tested | Deepak Raj | 2024-08-28 |
| [setup_time_sync.sh](server/setup_time_sync.sh) | This script sets up chrony (NTP) or systemd-timesyncd on Ubuntu | tested | Deepak Raj | 2024-08-28 |
| [setup_vscode.sh](setup/setup_vscode.sh) | Script to install Visual Studio Code on a Debian/Ubuntu system | tested | Deepak Raj | 2024-08-28 |

## Contributing

If you have a script that you would like to add to HackScripts, feel free to open a pull request. Please make sure that the script is well-documented and tested before submitting it.

Run `bash table_generator.sh` to rebuild `SCRIPT_TABLE.md` from the script headers, then copy the table into this file.
