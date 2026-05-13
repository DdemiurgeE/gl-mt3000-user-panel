#!/bin/sh
echo "Content-Type: application/json"
echo ""

iwinfo wlan0 scan 2>/dev/null > /tmp/_scan.txt
iwinfo wlan1 scan 2>/dev/null >> /tmp/_scan.txt

awk '
BEGIN { ssid=""; sig=-100; enc="wpa"; n=0; started=0 }

/^Cell [0-9]+ - Address:/ {
  if (started && ssid != "" && ssid != "unknown") store()
  started=1; ssid=""; sig=-100; enc="wpa"
}

/ESSID:/ {
  s=$0; sub(/.*ESSID: *"/, "", s); sub(/".*/, "", s)
  gsub(/\\/, "\\\\", s); gsub(/"/, "\\\"", s)
  ssid=s
}

/Signal:/ {
  for(i=1;i<=NF;i++) if($i+0==$i && $i<0) { sig=int($i); break }
}

/Encryption:/ { enc=(/none/ ? "none" : "wpa") }

END {
  if (started && ssid != "" && ssid != "unknown") store()
  # sort by signal desc (bubble — n is small)
  for (i=1; i<=n; i++)
    for (j=i+1; j<=n; j++)
      if (sigs[j] > sigs[i]) {
        ts=ssids[i]; ssids[i]=ssids[j]; ssids[j]=ts
        ts=sigs[i];  sigs[i]=sigs[j];  sigs[j]=ts
        ts=encs[i];  encs[i]=encs[j];  encs[j]=ts
      }
  # dedupe and print
  printf "["
  first=1
  for (i=1; i<=n; i++) {
    if (seen[ssids[i]]++) continue
    if (!first) printf ","
    printf "{\"ssid\":\"%s\",\"signal\":%d,\"enc\":\"%s\"}", ssids[i], sigs[i], encs[i]
    first=0
  }
  printf "]"
}

function store() {
  if (ssid ~ /^[ \t]/ || ssid ~ /ESSID/ || length(ssid)==0) return
  n++; ssids[n]=ssid; sigs[n]=sig; encs[n]=enc
}
' /tmp/_scan.txt

rm -f /tmp/_scan.txt
