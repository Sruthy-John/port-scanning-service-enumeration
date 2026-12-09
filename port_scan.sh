#!/bin/bash

###############################################
# COLOR DEFINITIONS
###############################################
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

###############################################
# Port Scanning and Service Enumeration Script
# CST4552 practical project - Shekha Jyothi and Sruthy John
#
# Use ONLY against systems you own or are explicitly
# authorized to test (e.g. an isolated lab).
###############################################

###############################################
# PRE-FLIGHT CHECKS
###############################################
for tool in nmap curl openssl ping awk sed grep tee; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "[!] Required tool not found: $tool"
        exit 1
    fi
done

###############################################
# REPORT FILE
###############################################
LOGFILE="scan_log_$(date +%F_%H-%M-%S).txt"
touch "$LOGFILE"

###############################################
# ASCII BANNER
###############################################
clear
echo -e "${CYAN}"
echo "==============================================="
echo "  ███╗   ███╗ █████╗ ██████╗ ███████╗██████╗ "
echo "  ████╗ ████║██╔══██╗██╔══██╗██╔════╝██╔══██╗"
echo "  ██╔████╔██║███████║██████╔╝█████╗  ██████╔╝"
echo "  ██║╚██╔╝██║██╔══██║██╔═══╝ ██╔══╝  ██╔══██╗"
echo "  ██║ ╚═╝ ██║██║  ██║██║     ███████╗██║  ██║"
echo "  ╚═╝     ╚═╝╚═╝  ╚═╝╚═╝     ╚══════╝╚═╝  ╚═╝"
echo "==============================================="
echo "      PORT SCANNING & SECURITY TOOL v2.0"
echo "           FULLY AUTOMATED EDITION"
echo "==============================================="
echo -e "${NC}"

if [[ $EUID -ne 0 ]]; then
    echo -e "${YELLOW}[!] Warning: OS detection (-O, -A) needs root. Run with sudo for full results.${NC}"
fi

################################################
# ONLY ONE INPUT – USED FOR ALL MODULES
################################################
echo -ne "${YELLOW}[+] Enter Target IPs (space separated): ${NC}"
read -a targets

echo -e "${BLUE}\n[+] Targets to scan: ${targets[*]} ...${NC}"
echo -e "Targets: ${targets[*]}" >> "$LOGFILE"

##################################################
# 1) MULTIPLE IP LIVE HOST SCAN
##################################################
echo -e "\n${YELLOW}===== LIVE HOST DISCOVERY =====${NC}" | tee -a "$LOGFILE"

live_targets=()   # <--- will store only hosts that are UP

for ip in "${targets[@]}"; do
    if ping -c 1 -W 1 "$ip" >/dev/null 2>&1; then
        echo -e "${GREEN}[UP] $ip${NC}"
        echo "[UP] $ip" >> "$LOGFILE"
        live_targets+=("$ip")
    else
        echo -e "${RED}[DOWN] $ip${NC}"
        echo "[DOWN] $ip" >> "$LOGFILE"
    fi
done

# If no live hosts, exit
if [ ${#live_targets[@]} -eq 0 ]; then
    echo -e "${RED}\n[!] No live hosts found. Exiting.${NC}"
    echo "[!] No live hosts found. Scan aborted." >> "$LOGFILE"
    exit 1
fi


##################################################
# PER-TARGET SCAN LOOP
##################################################
for target in "${live_targets[@]}"; do

    echo -e "\n${BLUE}[+] Starting Full Scan on $target ...${NC}"
    echo -e "Target: $target" >> "$LOGFILE"

    ##################################################
    # 2) FULL PORT SCANNING (TCP)
    ##################################################
    echo -e "\n${YELLOW}===== FULL PORT SCAN (TCP) =====${NC}" | tee -a "$LOGFILE"

    # Run TCP scan, capture AND display
    tcp_scan=$(nmap -sT -Pn -T4 --traceroute "$target")
    echo "$tcp_scan" | tee -a "$LOGFILE"

    ##################################################
    # 3) SERVICE ENUMERATION
    ##################################################
    echo -e "\n${YELLOW}===== SERVICE ENUMERATION =====${NC}" | tee -a "$LOGFILE"
    services=$(nmap -sV -T4 "$target")
    echo "$services" | tee -a "$LOGFILE"

    ##################################################
    # 4) ADVANCED NMAP AUTOMATION (OS + VERSION)
    ##################################################
    echo -e "\n${YELLOW}===== OS + VERSION DETECTION =====${NC}" | tee -a "$LOGFILE"
    osinfo=$(nmap -A -T4 "$target")
    echo "$osinfo" | tee -a "$LOGFILE"
    ##################################################
    # 5) RECON MODE
    ##################################################
    echo -e "\n${YELLOW}===== RECON MODE =====${NC}" | tee -a "$LOGFILE"
    recon=$(nmap -sC -sV -O -T4 "$target")
    echo "$recon" | tee -a "$LOGFILE"
    ##################################################
    # 6) BANNER GRABBING
    ##################################################
    echo -e "\n${YELLOW}===== BANNER GRABBING =====${NC}" | tee -a "$LOGFILE"
    banner=$(nmap -sV -T4 --script=banner "$target")
    echo "$banner" | tee -a "$LOGFILE"

    ##################################################
    # 7) WEB / SSL ENUM
    ##################################################
    echo -e "\n${YELLOW}===== WEB & SSL ENUMERATION =====${NC}" | tee -a "$LOGFILE"

    # Extract open TCP ports from tcp_scan (no trailing comma)
    open_ports=$(echo "$tcp_scan" \
        | awk '/^[0-9]+\/tcp/ && $2=="open"{print $1}' \
        | sed 's/\/tcp//g' \
        | tr '\n' ',' \
        | sed 's/,$//')

    echo -e "${CYAN}Open Ports: $open_ports${NC}"
    echo -e "Open Ports: $open_ports" >> "$LOGFILE"

    # Classify probable HTTP / HTTPS ports
    IFS=',' read -ra port_list <<< "$open_ports"
    http_ports=()
    https_ports=()

    for port in "${port_list[@]}"; do
        [[ -z "$port" ]] && continue
        case "$port" in
            80|8080|8000|8888)
                http_ports+=("$port")
                ;;
            443|8443)
                https_ports+=("$port")
                ;;
            *)
                # ignore non-web ports here
                ;;
        esac
    done

    # HTTP title enumeration (per-port)
    for p in "${http_ports[@]}"; do
        url="http://$target"
        [[ "$p" != "80" ]] && url="http://$target:$p"
        title=$(curl -sk --max-time 5 "$url" \
            | grep -i -o '<title[^>]*>.*</title>' \
            | head -n1)

        [[ -z "$title" ]] && title="[no <title> found]"

        echo "HTTP [$p] URL: $url" | tee -a "$LOGFILE"
        echo "HTTP [$p] Title: $title" | tee -a "$LOGFILE"
    done

    # HTTPS title + TLS info (per-port)
    for p in "${https_ports[@]}"; do
        url="https://$target"
        [[ "$p" != "443" ]] && url="https://$target:$p"

        title=$(curl -sk --max-time 5 "$url" \
            | grep -i -o '<title[^>]*>.*</title>' \
            | head -n1)
        [[ -z "$title" ]] && title="[no <title> found]"

        echo "HTTPS [$p] URL: $url" | tee -a "$LOGFILE"
        echo "HTTPS [$p] Title: $title" | tee -a "$LOGFILE"

        tls=$(echo | openssl s_client -servername "$target" -connect "$target:$p" 2>/dev/null \
            | awk -F':' '/Protocol|Cipher/{gsub(/^ +| +$/,"",$2); print $1 ": " $2}')

        if [[ -n "$tls" ]]; then
            echo "TLS [$p] Info:" | tee -a "$LOGFILE"
            echo "$tls" | tee -a "$LOGFILE"
        fi
    done

    ##################################################
    # 8) FIREWALL STATUS
    ##################################################
    echo -e "\n${YELLOW}===== FIREWALL STATUS =====${NC}" | tee -a "$LOGFILE"
    fw=$(nmap -Pn -sA -T4 "$target" | grep filtered)
    if [[ -n "$fw" ]]; then
        echo -e "${RED}Firewall Enabled${NC}"
        echo "Firewall: Enabled (filtered ports seen in ACK scan)" >> "$LOGFILE"
    else
        echo -e "${GREEN}Firewall Disabled${NC}"
        echo "Firewall: Disabled (no filtered ports seen in ACK scan)" >> "$LOGFILE"
    fi
    ##################################################
    # 9) NETWORK TOPOLOGY MAP (uses tcp_scan)
    ##################################################
    echo -e "\n${YELLOW}===== NETWORK PATH (TRACEROUTE) =====${NC}" | tee -a "$LOGFILE"

    trace=$(echo "$tcp_scan" | awk '
        /^HOP/{next}
        /^[[:space:]]*[0-9]+[[:space:]]/ {print}
    ')
    echo "$trace"

    echo -e "\nASCII PATH:"
    prev="YOU"
    echo "$trace" | while read -r hop; do
        next=$(echo "$hop" | awk '{print $4}')
        [[ -z "$next" ]] && continue
        echo -e "${CYAN}$prev ---> $next${NC}"
        prev=$next
    done

    ##################################################
    # 10) SAFE VULN CHECKS
    ##################################################
    echo -e "\n${YELLOW}===== SAFE VULNERABILITY CHECK =====${NC}" | tee -a "$LOGFILE"
    vuln=$(nmap -Pn -T4 --script vuln --script-args=unsafe=0 "$target")
    echo "$vuln" | tee -a "$LOGFILE"
    ##################################################
    # 11) PORT RISK SCORING
    ##################################################
    echo -e "\n${YELLOW}===== PORT RISK SCORE =====${NC}" | tee -a "$LOGFILE"
    total=0

    for port in $(echo "$open_ports" | tr ',' ' '); do
        [[ -z "$port" ]] && continue
        score=0
        [[ $port -eq 21 ]] && score=8
        [[ $port -eq 22 ]] && score=3
        [[ $port -eq 23 ]] && score=10
        [[ $port -eq 25 ]] && score=5
        [[ $port -eq 53 ]] && score=7
        [[ $port -eq 80 ]] && score=4
        [[ $port -eq 443 ]] && score=2
        [[ $port -eq 139 ]] && score=7
        [[ $port -eq 445 ]] && score=10
        [[ $port -eq 3306 ]] && score=8
        [[ $port -eq 3389 ]] && score=10

        total=$((total + score))

        if [[ $score -ge 8 ]]; then
            col=$RED
        elif [[ $score -ge 4 ]]; then
            col=$YELLOW
        else
            col=$GREEN
        fi

        echo -e "Port $port → ${col}$score/10${NC}"
    done

    echo -e "${RED}TOTAL HOST RISK SCORE: $total${NC}"

    ##################################################
    # 12) AUTO REMEDIATION GUIDE (FUNCTION ONLY)
    ##################################################
    generate_remediation_report() {
        echo "======================================================" | tee -a "$LOGFILE"
        echo "          RISKY PORTS & REMEDIATION GUIDE             " | tee -a "$LOGFILE"
        echo "======================================================" | tee -a "$LOGFILE"

        risky_ports=()

        while IFS=: read -r port service state; do
            if [[ "$state" == "open" ]]; then
                case "$port" in
                21)
                    risky_ports+=("$port")
                    echo "[HIGH] FTP port 21 is open." | tee -a "$LOGFILE"
                    echo "  ➤ Risk: Credentials sent in clear text." | tee -a "$LOGFILE"
                    echo "  ➤ Fix: Disable FTP or replace with SFTP." | tee -a "$LOGFILE"
                    echo "      systemctl disable vsftpd; systemctl stop vsftpd" | tee -a "$LOGFILE"
                    ;;
                22)
                    risky_ports+=("$port")
                    echo "[MEDIUM] SSH port 22 is open." | tee -a "$LOGFILE"
                    echo "  ➤ Risk: Possible brute force attacks." | tee -a "$LOGFILE"
                    echo "  ➤ Fix: Use key-based login, change port, disable root login." | tee -a "$LOGFILE"
                    echo "      PermitRootLogin no" | tee -a "$LOGFILE"
                    echo "      PasswordAuthentication no" | tee -a "$LOGFILE"
                    ;;
                23)
                    risky_ports+=("$port")
                    echo "[CRITICAL] Telnet port 23 open!" | tee -a "$LOGFILE"
                    echo "  ➤ Risk: Full plaintext authentication. Extremely dangerous." | tee -a "$LOGFILE"
                    echo "  ➤ Fix: Disable Telnet immediately. Replace with SSH." | tee -a "$LOGFILE"
                    echo "      systemctl disable telnet.socket; systemctl stop telnet.socket" | tee -a "$LOGFILE"
                    ;;
                25)
                    risky_ports+=("$port")
                    echo "[MEDIUM] SMTP port 25 open." | tee -a "$LOGFILE"
                    echo "  ➤ Risk: Spam relaying, spoofing issues." | tee -a "$LOGFILE"
                    echo "  ➤ Fix: Enable authentication, disable open relay." | tee -a "$LOGFILE"
                    echo "      Check postfix config: /etc/postfix/main.cf" | tee -a "$LOGFILE"
                    ;;
                53)
                    risky_ports+=("$port")
                    echo "[HIGH] DNS port 53 open." | tee -a "$LOGFILE"
                    echo "  ➤ Risk: DNS amplification attacks." | tee -a "$LOGFILE"
                    echo "  ➤ Fix: Disable recursion, restrict clients." | tee -a "$LOGFILE"
                    echo "      recursion no;" | tee -a "$LOGFILE"
                    ;;
                80)
                    risky_ports+=("$port")
                    echo "[LOW] HTTP port 80 open." | tee -a "$LOGFILE"
                    echo "  ➤ Risk: No encryption." | tee -a "$LOGFILE"
                    echo "  ➤ Fix: Redirect to HTTPS, enable TLS." | tee -a "$LOGFILE"
                    echo "      certbot --apache" | tee -a "$LOGFILE"
                    ;;
                139|445)
                    risky_ports+=("$port")
                    echo "[HIGH] SMB port $port open." | tee -a "$LOGFILE"
                    echo "  ➤ Risk: Ransomware & worm propagation." | tee -a "$LOGFILE"
                    echo "  ➤ Fix: Disable SMBv1, restrict SMB access." | tee -a "$LOGFILE"
                    echo "      server min protocol = SMB2" | tee -a "$LOGFILE"
                    ;;
                3306)
                    risky_ports+=("$port")
                    echo "[HIGH] MySQL port 3306 open." | tee -a "$LOGFILE"
                    echo "  ➤ Risk: Remote DB exploitation." | tee -a "$LOGFILE"
                    echo "  ➤ Fix: Bind MySQL to localhost only." | tee -a "$LOGFILE"
                    echo "      bind-address=127.0.0.1" | tee -a "$LOGFILE"
                    ;;
                3389)
                    risky_ports+=("$port")
                    echo "[CRITICAL] RDP port 3389 open." | tee -a "$LOGFILE"
                    echo "  ➤ Risk: Very common attack vector." | tee -a "$LOGFILE"
                    echo "  ➤ Fix: Use VPN-only access or move to non-default port." | tee -a "$LOGFILE"
                    echo "      netsh advfirewall firewall set rule group=\"remote desktop\" new enable=no" | tee -a "$LOGFILE"
                    ;;
                *)
                    ;;
                esac
            fi
        done <<< "$SCAN_RESULTS"

        echo "------------------------------------------------------" | tee -a "$LOGFILE"
        if [[ ${#risky_ports[@]} -eq 0 ]]; then
            echo "[+] No risky ports found. Very good!" | tee -a "$LOGFILE"
        else
            echo "[!] Total risky ports: ${#risky_ports[@]}" | tee -a "$LOGFILE"
            echo "      Ports: ${risky_ports[*]}" | tee -a "$LOGFILE"
        fi
        echo "------------------------------------------------------" | tee -a "$LOGFILE"
    }

    # Build SCAN_RESULTS from tcp_scan output
    SCAN_RESULTS=$(echo "$tcp_scan" | awk '/^[0-9]+\/tcp/ {print $1":"$3":"$2}' | sed 's/\/tcp//')

    # CALL THE REMEDIATION FUNCTION
    generate_remediation_report
    ##################################################
    # 13) SUMMARY SECTION
    ##################################################
    echo -e "\n${GREEN}============= SUMMARY =============${NC}" | tee -a "$LOGFILE" 
    echo -e "Target: $target" | tee -a "$LOGFILE"
    echo -e "Open Ports: $open_ports" | tee -a "$LOGFILE"
    echo -e "Firewall: $( [[ -n "$fw" ]] && echo Enabled || echo Disabled )" | tee -a "$LOGFILE"
    echo -e "Total Risk Score: $total" | tee -a "$LOGFILE"
    echo -e "Services:\n$services" | tee -a "$LOGFILE"
    echo -e "====================================" | tee -a "$LOGFILE"


done


##################################################
# 14) FINAL MESSAGE
##################################################
echo -e "\n${GREEN}===== FULL SCAN COMPLETE =====${NC}"
echo -e "${CYAN}The report file is saved in: ${LOGFILE}${NC}"
