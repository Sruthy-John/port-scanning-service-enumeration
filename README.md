# Port Scanning and Service Enumeration Script

**Shekha Jyothi and Sruthy John** · CST4552 Practical Project · Middlesex University · 2025–26

A Bash script that automates network reconnaissance with Nmap. It takes one or more target IPs once, checks which hosts are live, and then runs port scanning, service and OS detection, banner grabbing, web and TLS checks, a firewall check, traceroute, Nmap vulnerability scripts, port risk scoring and a remediation guide for each live host. Everything is shown on screen and saved to a timestamped log file.

> **Authorized use only.** Run this script only against systems you own or have written permission to test. All results below came from virtual machines in an isolated lab.

## What the script does

![Script workflow from target input to final summary](flowchart.png)

| Step | Module | Command or method |
| --- | --- | --- |
| 1 | Live host discovery | `ping -c 1 -W 1 <ip>`; only live hosts are scanned further |
| 2 | TCP port scan with traceroute | `nmap -sT -Pn -T4 --traceroute <ip>` (Nmap's default top 1,000 ports) |
| 3 | Service enumeration | `nmap -sV -T4 <ip>` |
| 4 | OS and version detection | `nmap -A -T4 <ip>` |
| 5 | Recon mode | `nmap -sC -sV -O -T4 <ip>` |
| 6 | Banner grabbing | `nmap -sV -T4 --script=banner <ip>` |
| 7 | Web and TLS enumeration | `curl` reads page titles on ports 80, 8000, 8080, 8888, 443 and 8443; `openssl s_client` reads the TLS protocol and cipher |
| 8 | Firewall check | `nmap -Pn -sA -T4 <ip>`; reports "Enabled" if the ACK scan shows filtered ports |
| 9 | Network path | Traceroute hops from step 2, drawn as a simple text path |
| 10 | Vulnerability scripts | `nmap -Pn -T4 --script vuln --script-args=unsafe=0 <ip>` |
| 11 | Port risk scoring | Fixed score out of 10 per well-known port (e.g. Telnet 23, SMB 445 and RDP 3389 score 10), summed per host |
| 12 | Remediation guide | Risk and fix advice for open FTP, SSH, Telnet, SMTP, DNS, HTTP, SMB, MySQL and RDP ports |
| 13 | Summary | Per-host summary of open ports, firewall status, risk score and services |

## Requirements

- Kali Linux or another Linux distribution with Bash
- `nmap`, `curl`, `openssl`, and standard GNU tools (`ping`, `awk`, `sed`, `grep`, `tee`)
- Root privileges for OS detection (`-O` and `-A`)

## Usage

```bash
chmod +x port_scan.sh
sudo ./port_scan.sh
```

Enter one or more target IPs separated by spaces when prompted. The report is saved as `scan_log_<date>_<time>.txt` in the current folder.

## Lab results

The script was run from Kali Linux against Metasploitable 3 and Ubuntu Server virtual machines on two lab subnets (5 December 2025).

| Target | Open TCP ports | Firewall check | Web titles | Total risk score | Highest-risk ports |
| --- | --- | --- | --- | ---: | --- |
| 192.168.1.41 (Metasploitable 3) | 21, 22, 80, 445, 631, 3306, 8080 | Enabled | 80: Index of / · 8080: Error 404 | 33 | 445 (10), 21 (8), 3306 (8) |
| 192.168.1.22 (Ubuntu Server) | 22, 23, 139, 445 | Enabled | None | 30 | 23 (10), 445 (10), 139 (7) |
| 192.168.0.156 (Metasploitable 3) | 21, 22, 80, 445, 631, 3306, 8080 | Enabled | 80: Index of / · 8080: Error 404 | 33 | 445 (10), 21 (8), 3306 (8) |
| 192.168.0.184 (Ubuntu Server) | 22, 23, 139, 445 | Enabled | None | 30 | 23 (10), 445 (10), 139 (7) |

The Metasploitable 3 hosts exposed more services, including FTP, MySQL and two web servers. The Ubuntu Server hosts exposed fewer services, but Telnet and SMB were open and both scored 10 out of 10.

![Risk score, traceroute and summary for the Metasploitable 3 host 192.168.1.41](sample-output-metasploitable3.png)

![Risk score, traceroute and summary for the Ubuntu Server host 192.168.1.22](sample-output-ubuntu-server.png)

## Limitations

- The TCP scan covers Nmap's default top 1,000 ports, not all 65,535. Add `-p-` for a full scan.
- Risk scores are fixed values per port number. They do not consider the service version or the vulnerability-script results.
- The firewall check is a heuristic based on filtered ports in an ACK scan.
- The Nmap `vuln` script category can still send intrusive probes, which is another reason to scan authorized lab systems only.
- Targets are scanned one after another, so large networks take a long time.

## Future improvements

- Parallel scanning for large IP ranges
- UDP and SNMP scanning
- HTML, PDF or JSON reports
- Links to online vulnerability databases such as CVE feeds
- A configuration file for custom ports and scan options

## Changes since the original submission

- Only hosts that respond to ping are scanned. The original loop scanned every entered IP, including hosts marked down.
- The script checks that required tools are installed and warns when it is not run as root.
- The firewall result is now written to the log file as well as the screen.
