
#!/bin/bash

set -e

# Remove proxy settings
echo "Removing proxy settings..."
sudo sed -i '/http[s]_proxy/d;/ftp_proxy/d;/no_proxy/d' /etc/environment /etc/profile /etc/sysconfig/proxy 2>/dev/null || true
unset http_proxy https_proxy ftp_proxy no_proxy

# Add DNS nameservers
echo "Adding DNS nameservers..."
echo -e "nameserver 10.56.56.56
nameserver 10.56.56.156" | sudo tee /etc/resolv.conf > /dev/null

# Detect OS
source /etc/os-release
OS=$ID
VERSION=$VERSION_ID

echo "Detected OS: $OS $VERSION"

# Download certificates
echo "Downloading GE Healthcare root CA certificates..."
sudo wget http://10.12.62.154/gehealthcarerootca1.crt -O /tmp/gehealthcarerootca1.crt
sudo wget http://10.12.62.154/gehealthcarerootca2.crt -O /tmp/gehealthcarerootca2.crt

# Install certificates based on OS
if [[ "$OS" == "sles" ]]; then
    echo "Installing certificates on SLES..."
    sudo cp /tmp/gehealthcarerootca*.crt /etc/pki/trust/anchors/
    sudo update-ca-certificates
elif [[ "$OS" == "ubuntu" ]]; then
    echo "Installing certificates on Ubuntu..."
    sudo cp /tmp/gehealthcarerootca*.crt /usr/local/share/ca-certificates/
    sudo update-ca-certificates
elif [[ "$OS" == "rocky" || "$OS" == "rhel" ]]; then
    echo "Installing certificates on Rocky/RHEL..."
    sudo cp /tmp/gehealthcarerootca*.crt /etc/pki/ca-trust/source/anchors/
    sudo update-ca-trust extract
else
    echo "Unsupported OS: $OS"
    exit 1
fi

#certificates checking
echo "✅ Proxy settings removed and root CA certificates installed."

# Detect OS
source /etc/os-release
OS=$ID
VERSION=$VERSION_ID

echo "Detected OS: $OS $VERSION"

# Install Microsoft Defender ATP
if [[ "$OS" == "sles" ]]; then
    echo "Installing Microsoft Defender ATP on SLES..."
    sudo zypper ar -c -f -n microsoft-prod https://packages.microsoft.com/config/sles/15/prod.repo
    sudo rpm --import https://packages.microsoft.com/keys/microsoft.asc
    sudo zypper --gpg-auto-import-keys --non-interactive refresh
    sudo zypper --non-interactive install mdatp
elif [[ "$OS" == "ubuntu" ]]; then
    echo "Installing Microsoft Defender ATP on Ubuntu..."
    wget https://packages.microsoft.com/config/ubuntu/$VERSION/prod.list -O microsoft-prod.list
    sudo mv microsoft-prod.list /etc/apt/sources.list.d/microsoft-prod.list
    wget https://packages.microsoft.com/keys/microsoft.asc -O microsoft.asc
    sudo gpg --dearmor < microsoft.asc | sudo tee /etc/apt/trusted.gpg.d/microsoft.gpg > /dev/null
    sudo apt-get update
    sudo apt-get install -y mdatp
elif [[ "$OS" == "rocky" || "$OS" == "rhel" ]]; then
    echo "Installing Microsoft Defender ATP on Rocky Linux..."
    wget https://packages.microsoft.com/config/rhel/8/prod.repo -O microsoft-prod.repo
    sudo mv microsoft-prod.repo /etc/yum.repos.d/microsoft-prod.repo
    wget https://packages.microsoft.com/keys/microsoft.asc -O microsoft.asc
    sudo rpm --import microsoft.asc
    sudo dnf -y install mdatp
else
    echo "Unsupported OS: $OS"
    exit 1
fi

# Download and run onboarding script
sudo echo "Running onboarding script..."
sudo wget http://10.12.62.154/MicrosoftDefenderATPOnboardingLinuxServer.py -O MicrosoftDefenderATPOnboardingLinuxServer.py
sudo chmod +x MicrosoftDefenderATPOnboardingLinuxServer.py
sudo python3 MicrosoftDefenderATPOnboardingLinuxServer.py

# Enable real-time protection
sudo echo "Enabling real-time protection..."
sudo mdatp config real-time-protection --value enabled

# Start and check mdatp service
echo "Starting mdatp service..."
sudo systemctl start mdatp
sudo systemctl status mdatp

# Final health and connectivity checks
echo "Running Defender diagnostics..."
mdatp health
mdatp connectivity test

echo "Installation and configuration completed successfully.
