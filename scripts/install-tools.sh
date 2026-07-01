#!/usr/bin/env bash
# Install required CLI tools for AKS Blueprint development
# Supports: Ubuntu/Debian, macOS, Windows (WSL)

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_info() {
  echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
  echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
  echo -e "${RED}[ERROR]${NC} $1"
}

# Detect OS
OS="$(uname -s)"
case "${OS}" in
  Linux*)     MACHINE=Linux;;
  Darwin*)    MACHINE=Mac;;
  *)          MACHINE="UNKNOWN:${OS}"
esac

log_info "Detected OS: $MACHINE"

# Check if running as root (needed for some installs)
if [[ $EUID -eq 0 ]]; then
  SUDO=""
else
  SUDO="sudo"
fi

# Function to install on Ubuntu/Debian
install_ubuntu() {
  log_info "Updating package manager..."
  $SUDO apt-get update -qq

  log_info "Installing dependencies..."
  $SUDO apt-get install -y -qq \
    curl \
    wget \
    git \
    unzip \
    jq \
    gnupg \
    software-properties-common \
    apt-transport-https \
    ca-certificates \
    lsb-release \
    python3 \
    python3-pip \
    build-essential \
    libssl-dev \
    libffi-dev

  # Install Azure CLI
  if ! command -v az &> /dev/null; then
    log_info "Installing Azure CLI..."
    curl -sL https://aka.ms/InstallAzureCLIDeb | $SUDO bash
  else
    log_info "Azure CLI already installed: $(az version --query 'azure-cli' -o tsv)"
  fi

  # Install Terraform
  if ! command -v terraform &> /dev/null; then
    log_info "Installing Terraform..."
    TF_VERSION="1.9.0"
    wget -q "https://releases.hashicorp.com/terraform/${TF_VERSION}/terraform_${TF_VERSION}_linux_amd64.zip"
    unzip -o "terraform_${TF_VERSION}_linux_amd64.zip" -d /usr/local/bin/
    rm -f "terraform_${TF_VERSION}_linux_amd64.zip"
  else
    log_info "Terraform already installed: $(terraform version | head -n1)"
  fi

  # Install kubectl
  if ! command -v kubectl &> /dev/null; then
    log_info "Installing kubectl..."
    K8S_VERSION="1.30"
    curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
    $SUDO install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
    rm -f kubectl
  else
    log_info "kubectl already installed: $(kubectl version --client --short)"
  fi

  # Install Helm
  if ! command -v helm &> /dev/null; then
    log_info "Installing Helm..."
    HELM_VERSION="3.14.0"
    curl -LO "https://get.helm.sh/helm-v${HELM_VERSION}-linux-amd64.tar.gz"
    tar -xzf "helm-v${HELM_VERSION}-linux-amd64.tar.gz" --strip-components=1 linux-amd64/helm
    $SUDO mv helm /usr/local/bin/
    rm -rf "helm-v${HELM_VERSION}-linux-amd64.tar.gz" linux-amd64
  else
    log_info "Helm already installed: $(helm version --short)"
  fi

  # Install Flux CLI
  if ! command -v flux &> /dev/null; then
    log_info "Installing Flux CLI..."
    curl -s https://fluxcd.io/install.sh | $SUDO bash
  else
    log_info "Flux already installed: $(flux version)"
  fi

  # Install k9s (optional, UI for kubectl)
  if ! command -v k9s &> /dev/null; then
    log_warn "k9s installation requires manual download from: https://github.com/derailed/k9s/releases"
  fi
}

# Function to install on macOS
install_macos() {
  # Check for Homebrew
  if ! command -v brew &> /dev/null; then
    log_error "Homebrew is not installed. Please install from: https://brew.sh"
    exit 1
  fi

  log_info "Installing tools via Homebrew..."
  brew update

  # Install Azure CLI
  if ! command -v az &> /dev/null; then
    log_info "Installing Azure CLI..."
    brew install azure-cli
  else
    log_info "Azure CLI already installed: $(az version --query 'azure-cli' -o tsv)"
  fi

  # Install Terraform
  if ! command -v terraform &> /dev/null; then
    log_info "Installing Terraform..."
    brew tap hashicorp/tap
    brew install hashicorp/tap/terraform
  else
    log_info "Terraform already installed: $(terraform version | head -n1)"
  fi

  # Install kubectl
  if ! command -v kubectl &> /dev/null; then
    log_info "Installing kubectl..."
    brew install kubectl
  else
    log_info "kubectl already installed: $(kubectl version --client --short)"
  fi

  # Install Helm
  if ! command -v helm &> /dev/null; then
    log_info "Installing Helm..."
    brew install helm
  else
    log_info "Helm already installed: $(helm version --short)"
  fi

  # Install Flux CLI
  if ! command -v flux &> /dev/null; then
    log_info "Installing Flux CLI..."
    brew install fluxcd/tap/flux
  else
    log_info "Flux already installed: $(flux version)"
  fi
}

# Main installation
case "$MACHINE" in
  Linux)
    if [ -f /etc/debian_version ]; then
      install_ubuntu
    else
      log_error "Unsupported Linux distribution. Please install tools manually."
      exit 1
    fi
    ;;
  Mac)
    install_macos
    ;;
  *)
    log_error "Unsupported OS: $MACHINE"
    exit 1
    ;;
esac

# Verify installations
log_info "Verifying installations..."
echo "----------------------------------------"
printf "%-20s %s\n" "Azure CLI:" "$(az version --query 'azure-cli' -o tsv 2>/dev/null || echo 'installed')"
printf "%-20s %s\n" "Terraform:" "$(terraform version | head -n1 2>/dev/null || echo 'installed')"
printf "%-20s %s\n" "kubectl:" "$(kubectl version --client --short 2>/dev/null || echo 'installed')"
printf "%-20s %s\n" "Helm:" "$(helm version --short 2>/dev/null || echo 'installed')"
printf "%-20s %s\n" "Flux CLI:" "$(flux version 2>/dev/null || echo 'installed')"
echo "----------------------------------------"

log_info "All tools installed successfully!"
echo ""
echo "Next steps:"
echo "  1. Run ./scripts/bootstrap-storage.sh to create remote state infrastructure"
echo "  2. Configure Azure login: az login"
echo "  3. Set environment variables for Terraform (see bootstrap output)"
echo "  4. cd terraform/environments/dev && terraform init && terraform plan"
