#!/bin/bash
# Linux Setup Script for TUNNELD VPN
# Usage: ./setup.sh [build|run|clean|check]

set -e

PROJECT_PATH="$HOME/taented_vpn"
ACTION="${1:-build}"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

function print_status() {
    echo -e "${CYAN}[*]${NC} $1"
}

function print_error() {
    echo -e "${RED}[✗]${NC} $1"
}

function print_success() {
    echo -e "${GREEN}[✓]${NC} $1"
}

function print_warning() {
    echo -e "${YELLOW}[!]${NC} $1"
}

function check_prerequisites() {
    print_status "Checking prerequisites..."
    
    # Check if running as root
    if [[ $EUID -ne 0 ]]; then
        print_warning "Not running as root - will need sudo for network operations"
    else
        print_success "Running as root"
    fi
    
    # Check Rust
    if ! command -v rustc &> /dev/null; then
        print_error "Rust not installed!"
        echo "Install from: https://sh.rustup.rs/"
        exit 1
    fi
    RUST_VERSION=$(rustc --version)
    print_success "Rust installed: $RUST_VERSION"
    
    # Check Cargo
    if ! command -v cargo &> /dev/null; then
        print_error "Cargo not installed!"
        exit 1
    fi
    CARGO_VERSION=$(cargo --version)
    print_success "Cargo installed: $CARGO_VERSION"
    
    # Check build tools
    if ! command -v gcc &> /dev/null; then
        print_error "GCC not found!"
        echo "Install: sudo apt-get install build-essential"
        exit 1
    fi
    
    print_success "Build tools available"
}

function install_dependencies() {
    print_status "Installing system dependencies..."
    
    if command -v apt-get &> /dev/null; then
        sudo apt-get update
        sudo apt-get install -y build-essential pkg-config libssl-dev libc-dev
    elif command -v dnf &> /dev/null; then
        sudo dnf install -y gcc pkg-config openssl-devel glibc-devel
    elif command -v yum &> /dev/null; then
        sudo yum install -y gcc pkg-config openssl-devel glibc-devel
    elif command -v pacman &> /dev/null; then
        sudo pacman -S --noconfirm base-devel openssl
    else
        print_warning "Unknown package manager - please install: gcc, pkg-config, openssl-dev, libc-dev"
    fi
    
    print_success "Dependencies installed"
}

function build_vpn() {
    print_status "Building TUNNELD VPN..."
    
    cd "$PROJECT_PATH"
    cargo build --release
    
    if [ $? -ne 0 ]; then
        print_error "Build failed!"
        exit 1
    fi
    
    print_success "Build successful!"
    echo "Executable: $PROJECT_PATH/target/release/tunneld"
}

function run_vpn() {
    print_status "Starting TUNNELD VPN..."
    
    EXEC_PATH="$PROJECT_PATH/target/release/tunneld"
    if [ ! -f "$EXEC_PATH" ]; then
        print_error "Executable not found - run 'sudo ./setup.sh build' first"
        exit 1
    fi
    
    print_warning "Note: This program modifies network configuration"
    print_status "Available states: us-al, us-ca, us-tx, us-ny, us-fl"
    
    # Check if VPN_STATE is set
    if [ -z "$VPN_STATE" ]; then
        read -p "Enter VPN state (e.g., us-ca): " VPN_STATE
    fi
    
    export VPN_STATE
    
    # Run with sudo if not already root
    if [[ $EUID -ne 0 ]]; then
        sudo VPN_STATE="$VPN_STATE" "$EXEC_PATH"
    else
        VPN_STATE="$VPN_STATE" "$EXEC_PATH"
    fi
}

function clean_build() {
    print_status "Cleaning build artifacts..."
    
    cd "$PROJECT_PATH"
    cargo clean
    
    print_success "Clean complete"
}

function check_status() {
    print_status "Checking network status..."
    
    # Check if TUN interface exists
    if ip link show tunneld &> /dev/null; then
        print_success "TUN interface 'tunneld' found"
        ip addr show tunneld | grep "inet " || true
    else
        print_warning "TUN interface 'tunneld' not found (will be created on next run)"
    fi
    
    # Check default route
    if ip route show | grep -q "default"; then
        print_success "Default route configured"
        ip route show | grep "default" | head -1
    else
        print_warning "No default route found"
    fi
    
    # Check DNS
    if grep -q "nameserver 1.1.1.1" /etc/resolv.conf 2>/dev/null; then
        print_success "DNS configured to 1.1.1.1"
    else
        print_warning "DNS may need configuration"
    fi
}

function cleanup_interface() {
    print_status "Cleaning up TUN interface..."
    
    if ip link show tunneld &> /dev/null; then
        sudo ip link del tunneld 2>/dev/null || true
        print_success "Interface removed"
    else
        print_warning "Interface not found"
    fi
}

# Main
clear
echo -e "${CYAN}════════════════════════════════════════════════════${NC}"
echo -e "${CYAN}  TUNNELD VPN - Linux Setup & Control Script${NC}"
echo -e "${CYAN}════════════════════════════════════════════════════${NC}"
echo

check_prerequisites

case "$ACTION" in
    build)
        install_dependencies
        build_vpn
        ;;
    run)
        if [ ! -f "$PROJECT_PATH/target/release/tunneld" ]; then
            install_dependencies
            build_vpn
        fi
        run_vpn
        ;;
    clean)
        clean_build
        ;;
    check)
        if [[ $EUID -ne 0 ]]; then
            sudo bash "$0" check
        else
            check_status
        fi
        ;;
    cleanup)
        if [[ $EUID -eq 0 ]]; then
            cleanup_interface
        else
            sudo bash "$0" cleanup
        fi
        ;;
    *)
        echo "Usage: $0 [build|run|clean|check|cleanup]"
        echo ""
        echo "Commands:"
        echo "  build   - Build TUNNELD (install dependencies if needed)"
        echo "  run     - Build (if needed) and run TUNNELD"
        echo "  clean   - Clean build artifacts"
        echo "  check   - Check network configuration status"
        echo "  cleanup - Remove TUN interface"
        exit 1
        ;;
esac

echo
echo -e "${CYAN}════════════════════════════════════════════════════${NC}"
