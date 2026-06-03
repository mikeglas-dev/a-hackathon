$ErrorActionPreference = "Stop"

$CompartmentId = "ocid1.compartment.oc1..aaaaaaaammenkksri4pranfwesjpfymxrgwf6nhuzntnc4meqrhcaav6wcta"
$Prefix = "media-oracle"
$Domain = "media-oracle.duckdns.org"
$Shape = "VM.Standard.A1.Flex"
$Ocpus = 1
$MemoryInGBs = 6
$VpcCidr = "10.42.0.0/16"
$SubnetCidr = "10.42.1.0/24"
$DnsLabel = "mediaoci"
$SubnetDnsLabel = "mediaapp"
$AvailabilityDomains = @(
  "WZkv:US-ASHBURN-AD-1",
  "WZkv:US-ASHBURN-AD-2",
  "WZkv:US-ASHBURN-AD-3"
)

function Invoke-Oci {
  param([Parameter(ValueFromRemainingArguments = $true)][string[]]$OciArgs)

  $output = & oci @OciArgs
  if ($LASTEXITCODE -ne 0) {
    throw "OCI command failed: oci $($OciArgs -join ' ')"
  }
  return ($output | Out-String).Trim()
}

function Get-Data {
  param([string]$Json)
  if ([string]::IsNullOrWhiteSpace($Json)) {
    return @()
  }
  return @((ConvertFrom-Json $Json).data)
}

function Get-FirstByDisplayName {
  param(
    [array]$Items,
    [string]$DisplayName
  )
  return $Items | Where-Object { $_."display-name" -eq $DisplayName -and $_."lifecycle-state" -ne "TERMINATED" } | Select-Object -First 1
}

function Convert-TextToB64 {
  param([string]$Text)
  return [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($Text))
}

function Convert-FileToB64 {
  param([string]$Path)
  return [Convert]::ToBase64String([IO.File]::ReadAllBytes((Resolve-Path $Path)))
}

function ConvertTo-CompressedJson {
  param([object]$InputObject)
  return ConvertTo-Json -InputObject $InputObject -Compress -Depth 10
}

function Set-ContentLf {
  param(
    [string]$Path,
    [string]$Value
  )
  $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
  $normalized = ($Value -replace "`r`n", "`n") -replace "`r", "`n"
  [System.IO.File]::WriteAllText($Path, $normalized, $utf8NoBom)
}

function New-CloudInitWriteFile {
  param(
    [string]$Path,
    [string]$ContentB64,
    [string]$Permissions = "0644"
  )
@"
  - path: $Path
    owner: root:root
    permissions: '$Permissions'
    encoding: b64
    content: $ContentB64
"@
}

function New-RemotePackage {
  param([string]$PublicIp)

  $uploadDir = Join-Path (Get-Location) "oci-upload"
  New-Item -ItemType Directory -Path $uploadDir -Force | Out-Null

  Copy-Item -Path "index.html" -Destination (Join-Path $uploadDir "index.html") -Force
  Copy-Item -Path "styles.css" -Destination (Join-Path $uploadDir "styles.css") -Force
  Copy-Item -Path "app.js" -Destination (Join-Path $uploadDir "app.js") -Force
  Copy-Item -Path "classic_sitcom_comfort_catalog.json" -Destination (Join-Path $uploadDir "classic_sitcom_comfort_catalog.json") -Force

  $nginxConfig = @'
server {
    listen 80 default_server;
    listen [::]:80 default_server;
    server_name __DOMAIN__ _;

    root /var/www/media-oracle;
    index index.html;

    access_log /var/log/nginx/media-oracle.access.log;
    error_log /var/log/nginx/media-oracle.error.log;

    location / {
        try_files $uri $uri/ /index.html;
    }
}
'@ -replace "__DOMAIN__", $Domain
  Set-ContentLf -Path (Join-Path $uploadDir "media-oracle.nginx") -Value $nginxConfig

  $sslScript = @'
#!/usr/bin/env bash
set -euo pipefail

DOMAIN="__DOMAIN__"
LOG="/var/log/media-oracle-certbot.log"

exec >> "$LOG" 2>&1
echo "[$(date -Is)] Checking SSL readiness for $DOMAIN"

if [ -f "/etc/letsencrypt/live/$DOMAIN/fullchain.pem" ]; then
  echo "Certificate already exists."
  systemctl disable --now media-oracle-certbot.timer || true
  exit 0
fi

resolved_ip="$(getent ahostsv4 "$DOMAIN" | awk '{print $1; exit}')"
public_ip="$(curl -fsS https://api.ipify.org || true)"

if [ -z "$resolved_ip" ] || [ -z "$public_ip" ] || [ "$resolved_ip" != "$public_ip" ]; then
  echo "DNS is not ready. resolved=$resolved_ip public=$public_ip"
  exit 0
fi

certbot --nginx \
  --domain "$DOMAIN" \
  --non-interactive \
  --agree-tos \
  --redirect \
  --register-unsafely-without-email

systemctl reload nginx
systemctl disable --now media-oracle-certbot.timer || true
echo "SSL enabled for $DOMAIN"
'@ -replace "__DOMAIN__", $Domain
  Set-ContentLf -Path (Join-Path $uploadDir "enable-media-oracle-ssl") -Value $sslScript

  $certbotService = @'
[Unit]
Description=Try to enable Let's Encrypt SSL for media-oracle demo
After=network-online.target nginx.service
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/enable-media-oracle-ssl
'@
  Set-ContentLf -Path (Join-Path $uploadDir "media-oracle-certbot.service") -Value $certbotService

  $certbotTimer = @'
[Unit]
Description=Retry media-oracle Let's Encrypt setup until DNS points here

[Timer]
OnBootSec=2min
OnUnitActiveSec=5min
Persistent=true

[Install]
WantedBy=timers.target
'@
  Set-ContentLf -Path (Join-Path $uploadDir "media-oracle-certbot.timer") -Value $certbotTimer

  $remoteInstall = @'
#!/usr/bin/env bash
set -euxo pipefail

export DEBIAN_FRONTEND=noninteractive
cloud-init status --wait || true
while fuser /var/lib/dpkg/lock-frontend >/dev/null 2>&1 || \
      fuser /var/lib/dpkg/lock >/dev/null 2>&1 || \
      fuser /var/lib/apt/lists/lock >/dev/null 2>&1; do
  sleep 5
done
apt-get update
debconf-set-selections <<'DEBCONF'
iptables-persistent iptables-persistent/autosave_v4 boolean true
iptables-persistent iptables-persistent/autosave_v6 boolean true
DEBCONF
apt-get install -y nginx certbot python3-certbot-nginx curl iptables-persistent

open_web_port() {
  local port="$1"
  if ! iptables -C INPUT -p tcp -m state --state NEW -m tcp --dport "$port" -j ACCEPT 2>/dev/null; then
    iptables -I INPUT -p tcp -m state --state NEW -m tcp --dport "$port" -j ACCEPT
  fi
}

open_web_port 80
open_web_port 443
netfilter-persistent save || true

mkdir -p /var/www/media-oracle
cp /tmp/media-oracle-upload/index.html /var/www/media-oracle/index.html
cp /tmp/media-oracle-upload/styles.css /var/www/media-oracle/styles.css
cp /tmp/media-oracle-upload/app.js /var/www/media-oracle/app.js
cp /tmp/media-oracle-upload/classic_sitcom_comfort_catalog.json /var/www/media-oracle/classic_sitcom_comfort_catalog.json
chown -R www-data:www-data /var/www/media-oracle

cp /tmp/media-oracle-upload/media-oracle.nginx /etc/nginx/sites-available/media-oracle
rm -f /etc/nginx/sites-enabled/default
ln -sf /etc/nginx/sites-available/media-oracle /etc/nginx/sites-enabled/media-oracle

cp /tmp/media-oracle-upload/enable-media-oracle-ssl /usr/local/sbin/enable-media-oracle-ssl
chmod 0755 /usr/local/sbin/enable-media-oracle-ssl
cp /tmp/media-oracle-upload/media-oracle-certbot.service /etc/systemd/system/media-oracle-certbot.service
cp /tmp/media-oracle-upload/media-oracle-certbot.timer /etc/systemd/system/media-oracle-certbot.timer

nginx -t
systemctl enable nginx
systemctl restart nginx
systemctl daemon-reload
systemctl enable --now media-oracle-certbot.timer
'@
  Set-ContentLf -Path (Join-Path $uploadDir "remote-install.sh") -Value $remoteInstall

  return $uploadDir
}

function Invoke-Native {
  param(
    [string]$Exe,
    [string[]]$NativeArgs
  )
  & $Exe @NativeArgs
  if ($LASTEXITCODE -ne 0) {
    throw "$Exe failed with exit code $LASTEXITCODE"
  }
}

function Install-AppOverSsh {
  param([string]$PublicIp)

  $uploadDir = New-RemotePackage -PublicIp $PublicIp
  $privateKey = Join-Path $env:USERPROFILE ".ssh\id_rsa"
  $knownHosts = Join-Path $env:TEMP "media-oracle-known-hosts"
  $remote = "ubuntu@$PublicIp"
  $sshOptions = @(
    "-i", $privateKey,
    "-o", "StrictHostKeyChecking=no",
    "-o", "UserKnownHostsFile=$knownHosts",
    "-o", "ConnectTimeout=8"
  )

  Write-Host "Waiting for SSH on $PublicIp ..."
  $ready = $false
  for ($i = 0; $i -lt 60; $i++) {
    & ssh @sshOptions $remote "echo ready" 2>$null
    if ($LASTEXITCODE -eq 0) {
      $ready = $true
      break
    }
    Start-Sleep -Seconds 10
  }
  if (-not $ready) {
    throw "SSH did not become ready on $PublicIp"
  }

  Invoke-Native "ssh" ($sshOptions + @($remote, "rm -rf /tmp/media-oracle-upload && mkdir -p /tmp/media-oracle-upload"))
  Get-ChildItem -Path $uploadDir -File | ForEach-Object {
    Invoke-Native "scp" ($sshOptions + @($_.FullName, "${remote}:/tmp/media-oracle-upload/"))
  }
  Invoke-Native "ssh" ($sshOptions + @($remote, "chmod +x /tmp/media-oracle-upload/remote-install.sh && sudo /tmp/media-oracle-upload/remote-install.sh"))
}

Write-Host "Creating or reusing OCI resources in compartment $CompartmentId"

$vcns = Get-Data (Invoke-Oci network vcn list --compartment-id $CompartmentId --all)
$vcn = Get-FirstByDisplayName $vcns "$Prefix-vcn"
if (-not $vcn) {
  $vcn = (Invoke-Oci network vcn create `
    --compartment-id $CompartmentId `
    --cidr-block $VpcCidr `
    --display-name "$Prefix-vcn" `
    --dns-label $DnsLabel `
    --wait-for-state AVAILABLE | ConvertFrom-Json).data
}
$vcnId = $vcn.id
Write-Host "VCN: $vcnId"

$igws = Get-Data (Invoke-Oci network internet-gateway list --compartment-id $CompartmentId --vcn-id $vcnId --all)
$igw = Get-FirstByDisplayName $igws "$Prefix-igw"
if (-not $igw) {
  $igw = (Invoke-Oci network internet-gateway create `
    --compartment-id $CompartmentId `
    --vcn-id $vcnId `
    --is-enabled true `
    --display-name "$Prefix-igw" `
    --wait-for-state AVAILABLE | ConvertFrom-Json).data
}
$igwId = $igw.id
Write-Host "Internet Gateway: $igwId"

$routeTables = Get-Data (Invoke-Oci network route-table list --compartment-id $CompartmentId --vcn-id $vcnId --all)
$routeTable = Get-FirstByDisplayName $routeTables "$Prefix-rt"
if (-not $routeTable) {
  $routeRules = ConvertTo-CompressedJson @(
    @{
      destination = "0.0.0.0/0"
      destinationType = "CIDR_BLOCK"
      networkEntityId = $igwId
    }
  )
  $routeTable = (Invoke-Oci network route-table create `
    --compartment-id $CompartmentId `
    --vcn-id $vcnId `
    --display-name "$Prefix-rt" `
    --route-rules $routeRules `
    --wait-for-state AVAILABLE | ConvertFrom-Json).data
}
$routeTableId = $routeTable.id
Write-Host "Route Table: $routeTableId"

$securityLists = Get-Data (Invoke-Oci network security-list list --compartment-id $CompartmentId --vcn-id $vcnId --all)
$securityList = Get-FirstByDisplayName $securityLists "$Prefix-empty-sl"
if (-not $securityList) {
  $egressRules = ConvertTo-CompressedJson @(
    @{
      destination = "0.0.0.0/0"
      destinationType = "CIDR_BLOCK"
      protocol = "all"
      isStateless = $false
    }
  )
  $securityList = (Invoke-Oci network security-list create `
    --compartment-id $CompartmentId `
    --vcn-id $vcnId `
    --display-name "$Prefix-empty-sl" `
    --egress-security-rules $egressRules `
    --ingress-security-rules "[]" `
    --wait-for-state AVAILABLE | ConvertFrom-Json).data
}
$securityListId = $securityList.id
Write-Host "Security List: $securityListId"

$subnets = Get-Data (Invoke-Oci network subnet list --compartment-id $CompartmentId --vcn-id $vcnId --all)
$subnet = Get-FirstByDisplayName $subnets "$Prefix-public-subnet"
if (-not $subnet) {
  $securityListIds = ConvertTo-CompressedJson @($securityListId)
  $subnet = (Invoke-Oci network subnet create `
    --compartment-id $CompartmentId `
    --vcn-id $vcnId `
    --cidr-block $SubnetCidr `
    --display-name "$Prefix-public-subnet" `
    --dns-label $SubnetDnsLabel `
    --route-table-id $routeTableId `
    --security-list-ids $securityListIds `
    --prohibit-public-ip-on-vnic false `
    --wait-for-state AVAILABLE | ConvertFrom-Json).data
}
$subnetId = $subnet.id
Write-Host "Subnet: $subnetId"

$nsgs = Get-Data (Invoke-Oci network nsg list --compartment-id $CompartmentId --vcn-id $vcnId --all)
$nsg = Get-FirstByDisplayName $nsgs "$Prefix-public-nsg"
if (-not $nsg) {
  $nsg = (Invoke-Oci network nsg create `
    --compartment-id $CompartmentId `
    --vcn-id $vcnId `
    --display-name "$Prefix-public-nsg" `
    --wait-for-state AVAILABLE | ConvertFrom-Json).data
}
$nsgId = $nsg.id
Write-Host "NSG: $nsgId"

$nsgRules = Get-Data (Invoke-Oci network nsg rules list --nsg-id $nsgId --all)
$rulesToAdd = @()
$tcpIngressPorts = @(
  @{ port = 22; description = "SSH from public internet" },
  @{ port = 80; description = "HTTP from public internet" },
  @{ port = 443; description = "HTTPS from public internet" }
)
foreach ($portRule in $tcpIngressPorts) {
  $exists = $nsgRules | Where-Object {
    $_.direction -eq "INGRESS" -and
    $_.protocol -eq "6" -and
    $_.source -eq "0.0.0.0/0" -and
    $_."tcp-options"."destination-port-range".min -eq $portRule.port -and
    $_."tcp-options"."destination-port-range".max -eq $portRule.port
  }
  if (-not $exists) {
    $rulesToAdd += @{
      direction = "INGRESS"
      protocol = "6"
      source = "0.0.0.0/0"
      sourceType = "CIDR_BLOCK"
      isStateless = $false
      description = $portRule.description
      tcpOptions = @{ destinationPortRange = @{ min = $portRule.port; max = $portRule.port } }
    }
  }
}

$egressExists = $nsgRules | Where-Object {
  $_.direction -eq "EGRESS" -and
  $_.protocol -eq "all" -and
  $_.destination -eq "0.0.0.0/0"
}
if (-not $egressExists) {
  $rulesToAdd += @{
    direction = "EGRESS"
    protocol = "all"
    destination = "0.0.0.0/0"
    destinationType = "CIDR_BLOCK"
    isStateless = $false
    description = "Outbound internet for package install and Let's Encrypt"
  }
}

if ($rulesToAdd.Count -gt 0) {
  $rules = ConvertTo-CompressedJson $rulesToAdd
  Invoke-Oci network nsg rules add --nsg-id $nsgId --security-rules $rules | Out-Null
}

$images = Get-Data (Invoke-Oci compute image list --compartment-id $CompartmentId --shape $Shape --all)
$image = $images |
  Where-Object {
    $_."operating-system" -eq "Canonical Ubuntu" -and
    $_."operating-system-version" -like "24.04*" -and
    $_."display-name" -match "aarch64" -and
    $_."display-name" -notmatch "Minimal"
  } |
  Sort-Object { [datetime]$_."time-created" } -Descending |
  Select-Object -First 1
if (-not $image) {
  $image = $images |
    Where-Object {
      $_."operating-system" -eq "Canonical Ubuntu" -and
      $_."display-name" -match "aarch64" -and
      $_."display-name" -notmatch "Minimal"
    } |
    Sort-Object { [datetime]$_."time-created" } -Descending |
    Select-Object -First 1
}
if (-not $image) {
  throw "No Ubuntu image found for $Shape in this compartment/region."
}
$imageId = $image.id
Write-Host "Ubuntu image: $($image.'display-name')"

$sshPublicKeyPath = Join-Path $env:USERPROFILE ".ssh\id_rsa.pub"

$instances = Get-Data (Invoke-Oci compute instance list --compartment-id $CompartmentId --all)
$instance = Get-FirstByDisplayName $instances "$Prefix-vm"
if (-not $instance) {
  $shapeConfig = @{
    ocpus = $Ocpus
    memoryInGBs = $MemoryInGBs
  } | ConvertTo-Json -Depth 10
  $nsgIds = ConvertTo-CompressedJson @($nsgId)

  $shapeConfig | Set-Content -Path "oci-launch-shape-config.json" -Encoding UTF8
  $nsgIds | Set-Content -Path "oci-launch-nsg-ids.json" -Encoding UTF8

  $launchError = $null
  foreach ($ad in $AvailabilityDomains) {
    try {
      Write-Host "Launching $Shape in $ad ..."
      $instance = (Invoke-Oci compute instance launch `
        --compartment-id $CompartmentId `
        --availability-domain $ad `
        --shape $Shape `
        --shape-config "file://oci-launch-shape-config.json" `
        --image-id $imageId `
        --subnet-id $subnetId `
        --assign-public-ip true `
        --hostname-label "demo" `
        --vnic-display-name "$Prefix-vnic" `
        --nsg-ids "file://oci-launch-nsg-ids.json" `
        --ssh-authorized-keys-file $sshPublicKeyPath `
        --display-name "$Prefix-vm" `
        --wait-for-state RUNNING `
        --max-wait-seconds 900 | ConvertFrom-Json).data
      $launchError = $null
      break
    } catch {
      $launchError = $_
      Write-Warning "Launch failed in $ad. Trying next AD if available."
    }
  }
  if (-not $instance) {
    throw $launchError
  }
}

$instanceId = $instance.id
Write-Host "Instance: $instanceId"

$vnics = Get-Data (Invoke-Oci compute instance list-vnics --instance-id $instanceId)
$vnic = $vnics | Select-Object -First 1
$publicIp = $vnic."public-ip"
Write-Host "Public IP: $publicIp"

Install-AppOverSsh -PublicIp $publicIp

$dnsIp = $null
try {
  $dnsIp = (Resolve-DnsName $Domain -ErrorAction Stop | Where-Object { $_.Type -eq "A" } | Select-Object -First 1).IPAddress
} catch {
  $dnsIp = $null
}

$output = [ordered]@{
  domain = $Domain
  currentDomainIp = $dnsIp
  instancePublicIp = $publicIp
  httpIpUrl = "http://$publicIp/"
  httpDomainUrl = "http://$Domain/"
  httpsDomainUrl = "https://$Domain/"
  compartmentId = $CompartmentId
  vcnId = $vcnId
  subnetId = $subnetId
  nsgId = $nsgId
  instanceId = $instanceId
  cloudInitPath = $cloudInitPath
  sslStatus = if ($dnsIp -eq $publicIp) { "DNS points to instance; certbot timer should issue SSL shortly." } else { "DNS does not point to instance yet; update DuckDNS to the instance public IP." }
}

$output | ConvertTo-Json -Depth 10 | Set-Content -Path "oci-deployment-output.json" -Encoding UTF8
$output | ConvertTo-Json -Depth 10
